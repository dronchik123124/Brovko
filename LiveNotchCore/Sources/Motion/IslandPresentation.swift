import CoreGraphics

/// How visible a piece of content is and how it looks while it appears.
public struct ContentLook: Equatable, Sendable {
    public var opacity: Double
    public var blur: Double
    public var scale: Double

    public static let hidden = ContentLook(opacity: 0, blur: 0, scale: 1)

    /// - Parameter gather: how much of the way under the camera it goes while it fades, from 0 to 1.
    init(visibility: Double, motion: Motion, gather: Double = 0) {
        let shown = min(max(visibility, 0), 1)
        opacity = shown
        blur = motion.hiddenContentBlur * (1 - shown)
        let hidden = motion.hiddenContentScale + (motion.leavingContentScale - motion.hiddenContentScale) * gather
        scale = hidden + (1 - hidden) * shown
    }

    private init(opacity: Double, blur: Double, scale: Double) {
        self.opacity = opacity
        self.blur = blur
        self.scale = scale
    }
}

/// Everything needed to draw one frame.
public struct IslandFrame: Equatable, Sendable {
    public var contour: IslandContour
    public var lift: Double
    public var compact: ContentLook
    public var overlay: ContentLook
    public var card: ContentLook
    /// The indicator under the open card.
    public var row: ContentLook
    /// What a peek says under the compact content.
    public var line: ContentLook
    /// Filled part of the indicator bar, from 0 to 1. A bouncy spring may go a little past the ends.
    public var level: Double
    /// How far the last press at a limit has stretched the island: below zero to the left, above to the right.
    public var stretch: Double
}

/// The moving island. It owns one spring per number, so any new move starts from what is on screen.
public struct IslandPresentation: Equatable, Sendable {
    public private(set) var layout: IslandLayout
    /// Counts from the next move or push on, also when the shape stays the same.
    public var motion: Motion

    private var left: SpringValue
    private var right: SpringValue
    private var top: SpringValue
    private var bottom: SpringValue
    private var topRadius: SpringValue
    private var bottomRadius: SpringValue
    private var lift: SpringValue
    private var compact: SpringValue
    private var gather = SpringValue(0)
    private var overlay: SpringValue
    private var card: SpringValue
    private var row: SpringValue
    private var line: SpringValue
    private var level = SpringValue(0)
    private var pushLeft = SpringValue(0)
    private var pushRight = SpringValue(0)
    private var isPulled = false
    private var shownIndicator: HUD.Kind?

    private static let shape: [WritableKeyPath<IslandPresentation, SpringValue> & Sendable] = [
        \.left, \.right, \.top, \.bottom, \.topRadius, \.bottomRadius, \.lift,
    ]
    private static let rest: [WritableKeyPath<IslandPresentation, SpringValue> & Sendable] = [
        \.compact, \.gather, \.overlay, \.card, \.row, \.line, \.pushLeft, \.pushRight, \.level,
    ]

    public init(layout: IslandLayout, motion: Motion = Motion()) {
        self.layout = layout
        self.motion = motion
        let contour = layout.contour
        left = SpringValue(contour.left)
        right = SpringValue(contour.right)
        top = SpringValue(contour.top)
        bottom = SpringValue(contour.bottom)
        topRadius = SpringValue(contour.topRadius)
        bottomRadius = SpringValue(contour.bottomRadius)
        lift = SpringValue(layout.lift)
        compact = SpringValue(layout.content == .compact ? 1 : 0)
        overlay = SpringValue(layout.content == .overlay ? 1 : 0)
        card = SpringValue(layout.content == .card ? 1 : 0)
        row = SpringValue(layout.row == nil ? 0 : 1)
        line = SpringValue(layout.line == nil ? 0 : 1)
    }

    public var frame: IslandFrame {
        let contour = IslandContour(
            left: left.value - pushLeft.value,
            right: max(right.value + pushRight.value, left.value - pushLeft.value),
            top: top.value,
            bottom: max(bottom.value, top.value),
            topRadius: max(topRadius.value, 0),
            bottomRadius: max(bottomRadius.value, 0),
            isFloating: layout.contour.isFloating
        )
        return IslandFrame(
            contour: contour,
            lift: min(max(lift.value, 0), 1),
            compact: ContentLook(visibility: compact.value, motion: motion, gather: min(max(gather.value, 0), 1)),
            overlay: ContentLook(visibility: overlay.value, motion: motion),
            card: ContentLook(visibility: card.value, motion: motion),
            row: ContentLook(visibility: row.value, motion: motion),
            line: ContentLook(visibility: line.value, motion: motion),
            level: level.value,
            stretch: pushRight.value - pushLeft.value
        )
    }

    public var isMoving: Bool {
        (Self.shape + Self.rest).contains { !self[keyPath: $0].isSettled(within: $0 == \.level ? 0.001 : 0.02) }
    }

    public mutating func move(to next: IslandLayout, as move: Motion.Move, motion: Motion) {
        let hidesContent = layout.content != .none && next.content != layout.content
        self.motion = motion
        layout = next
        isPulled = false
        if move == .leave {
            leave(to: next)
        } else {
            aim(at: next, with: motion.spring(for: move), after: hidesContent && move == .close ? motion.closeDelay : 0)
            gather.animate(to: 0, with: motion.spring(for: .contentIn))
            show(\.compact, next.content == .compact)
        }
        show(\.overlay, next.content == .overlay)
        show(\.card, next.content == .card)
        show(\.row, next.row != nil)
        show(\.line, next.line != nil)
    }

    /// The shape does not jump to the fingers. Its target follows them and a quick spring closes the distance.
    public mutating func pull(_ direction: SwipeDirection, by distance: Double) {
        isPulled = true
        aim(at: layout.pulled(direction, by: distance), with: motion.spring(for: .follow))
    }

    public mutating func release() {
        guard isPulled else { return }
        isPulled = false
        aim(at: layout, with: motion.spring(for: .hoverIn))
    }

    /// The bar of an indicator that is still on screen moves to the new value. A new one starts from it.
    public mutating func setLevel(of overlay: Overlay?) {
        switch overlay {
        case .hud(let hud):
            let value = hud.isMuted ? 0 : hud.level
            if shownIndicator == hud.kind, max(self.overlay.value, row.value) >= 0.05 {
                level.animate(to: value, with: motion.spring(for: .bar))
            } else {
                level = SpringValue(value)
            }
            shownIndicator = hud.kind
        case .alert, .peek:
            shownIndicator = nil
        case nil:
            break
        }
    }

    /// Each new press adds less, because the island is already stretched.
    public mutating func push(_ limit: HUD.Limit) {
        let side: WritableKeyPath<IslandPresentation, SpringValue> = limit == .upper ? \.pushRight : \.pushLeft
        let stretched = min(max(self[keyPath: side].value / Motion.pushLimit, 0), 1)
        self[keyPath: side].animate(to: 0, with: motion.spring(for: .push))
        self[keyPath: side].push(velocity: motion.pushVelocity * (1 - stretched) * (1 - stretched))
    }

    /// Both sides swell at once, so the island stays in the middle.
    public mutating func pulse() {
        for side in [\IslandPresentation.pushLeft, \.pushRight] {
            self[keyPath: side].animate(to: 0, with: motion.spring(for: .push))
            self[keyPath: side].push(velocity: motion.pulseVelocity)
        }
    }

    public mutating func advance(by time: Double) {
        for value in Self.shape + Self.rest { self[keyPath: value].advance(by: time) }
        guard !isMoving else { return }
        finish()
    }

    /// Ends every movement at once. A hidden window gets no frames, so nothing would ever finish by itself.
    public mutating func finish() {
        for value in Self.shape + Self.rest { self[keyPath: value].snap(to: self[keyPath: value].destination) }
    }

    /// The pictures go under the camera together with the sides of the island.
    private mutating func leave(to next: IslandLayout) {
        let spring = motion.spring(for: .leave)
        aim(at: next, with: spring, after: motion.leaveDelay)
        for side in [\IslandPresentation.pushLeft, \.pushRight] {
            self[keyPath: side].animate(to: 0, with: motion.spring(for: .push))
            self[keyPath: side].push(velocity: motion.leaveVelocity)
        }
        // While they are fully visible their hidden size does not matter, so nothing jumps
        if compact.value > 0.99 { gather = SpringValue(1) } else { gather.animate(to: 1, with: spring) }
        compact.animate(to: 0, with: SpringCurve(duration: spring.duration, bounce: 0), after: motion.leaveDelay)
    }

    private mutating func aim(at next: IslandLayout, with spring: SpringCurve, after delay: Double = 0) {
        left.animate(to: next.contour.left, with: spring, after: delay)
        right.animate(to: next.contour.right, with: spring, after: delay)
        top.animate(to: next.contour.top, with: spring, after: delay)
        bottom.animate(to: next.contour.bottom, with: spring, after: delay)
        topRadius.animate(to: next.contour.topRadius, with: spring, after: delay)
        bottomRadius.animate(to: next.contour.bottomRadius, with: spring, after: delay)
        lift.animate(to: next.lift, with: SpringCurve(duration: spring.duration, bounce: 0), after: delay)
    }

    private mutating func show(_ content: WritableKeyPath<IslandPresentation, SpringValue>, _ isShown: Bool) {
        let isAppearing = isShown && self[keyPath: content].destination < 1
        self[keyPath: content].animate(
            to: isShown ? 1 : 0,
            with: motion.spring(for: isShown ? .contentIn : .contentOut),
            after: isAppearing ? motion.contentDelay : 0
        )
    }
}
