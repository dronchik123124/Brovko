import CoreGraphics

/// Where the island should come to rest for a given state. The springs do the way there.
public struct IslandLayout: Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case none
        case compact
        case overlay
        case card
    }

    public var contour: IslandContour
    public var content: Content
    /// From 0, flat on the glass, to 1, floating above the desktop.
    public var lift: CGFloat
    /// Where the content lies. It ignores the hover bump, so nothing inside shifts when the pointer comes.
    public var contentFrame: CGRect
    /// Where an indicator or a notice goes while the card is open.
    public var row: CGRect?
    /// Where a peek writes its line. It lies under the compact content, which stays where it is.
    public var line: CGRect?
    /// The part of a closed island that has to stay empty, because the camera is there.
    public var camera: CGSize

    static let hudWing: CGFloat = 78
    static let peekHeight: CGFloat = 28
    static let peekWidth: CGFloat = 270
    /// Earbuds need room for a name and three numbers in one line under a card.
    static let noticeWidth: CGFloat = 320
    static let deviceWidth: CGFloat = 296
    static let capsuleMiddle: CGFloat = 46
    static let cardRadius: CGFloat = 30
    static let rowHeight: CGFloat = 38
    /// A touch inside the outline of the hardware, whose corners measure 5 and 10.25 points.
    static let restingRadii = (top: CGFloat(4.5), bottom: CGFloat(10.6))

    /// Room for the largest card with its overshoot and shadow.
    public static let canvas = CGSize(width: 620, height: 320)

    public init(state: IslandState, geometry: NotchGeometry, maximumWing: CGFloat = 40) {
        let rest = geometry.restSize
        let isCapsule = geometry.style == .capsule
        let middle = isCapsule ? Self.capsuleMiddle : rest.width
        var width: CGFloat
        var height = rest.height
        var topRadius: CGFloat
        var bottomRadius: CGFloat
        lift = 0

        switch state.phase {
        case .hidden, .hover:
            width = rest.width
            topRadius = state.phase == .hover ? 6 : Self.restingRadii.top
            bottomRadius = state.phase == .hover ? 12 : Self.restingRadii.bottom
            content = .none
        case .compact:
            width = middle + 2 * maximumWing
            topRadius = 7
            bottomRadius = 13
            content = .compact
        case .hud:
            width = middle + 2 * Self.hudWing
            topRadius = 7
            bottomRadius = 14
            content = .overlay
        case .peek:
            let wanted = switch state.overlay {
            case .alert(.device): Self.deviceWidth
            case .alert: Self.noticeWidth
            default: Self.peekWidth
            }
            width = max(middle + 2 * maximumWing, wanted)
            height += Self.peekHeight
            topRadius = 8
            bottomRadius = 20
            content = state.overlay?.isPeek != true ? .overlay : state.compactActivity == nil ? .none : .compact
        case .expanded:
            let card = Self.cardSize(for: state.cardPage ?? .clock, agentRows: state.agentRows)
            width = state.overlay?.isAlert == true ? max(card.width, Self.noticeWidth) : card.width
            height = card.height + (isCapsule ? 0 : rest.height)
            topRadius = 12
            bottomRadius = Self.cardRadius
            content = .card
            lift = 1
        }

        camera = CGSize(width: middle, height: rest.height)
        let cameraHeight = content == .card && !isCapsule ? rest.height : 0
        contentFrame = CGRect(x: -width / 2, y: geometry.gap + cameraHeight, width: width, height: height - cameraHeight)
        if state.phase == .peek, state.overlay?.isPeek == true {
            line = CGRect(x: -width / 2, y: geometry.gap + rest.height, width: width, height: Self.peekHeight)
            contentFrame = CGRect(x: -middle / 2 - maximumWing, y: geometry.gap, width: middle + 2 * maximumWing, height: rest.height)
        }

        if content == .card, state.overlay?.isHUD == true || state.overlay?.isAlert == true {
            row = CGRect(x: -width / 2, y: contentFrame.maxY, width: width, height: Self.rowHeight)
            height += Self.rowHeight
        }

        if state.isRaised {
            width += Motion.hoverGrowth.width
            height += Motion.hoverGrowth.height
            lift = max(lift, 0.35)
        }

        var top = geometry.gap
        if isCapsule {
            topRadius = state.phase == .expanded ? Self.cardRadius : min(height / 2, 20)
            bottomRadius = topRadius
            if state.phase == .hidden {
                width *= 0.7
                top = -height - 2
            }
        }
        if !isCapsule, state.phase == .hidden, state.isPaused || state.isConcealed {
            // The right click has to work even now, and black over the camera cannot be seen.
            // Anywhere else nothing may be left on the screen.
            width = geometry.housing?.width ?? width
            height = geometry.housing?.height ?? 0
        }
        contour = IslandContour(
            left: -width / 2, right: width / 2, top: top, bottom: top + height,
            topRadius: topRadius, bottomRadius: bottomRadius, isFloating: isCapsule
        )
    }

    static let largestCard = CGSize(width: 480, height: 150)

    /// Where the pages of the card lie. It is the same for all of them, so nothing jumps when they turn.
    public var pagesFrame: CGRect {
        CGRect(origin: CGPoint(x: -Self.largestCard.width / 2, y: contentFrame.minY), size: Self.largestCard)
    }

    /// Size of the card below the camera, so the content never has to know about the notch.
    public static func cardSize(for page: CardPage, agentRows: Int = 1) -> CGSize {
        switch page {
        case .clock: CGSize(width: 340, height: 92)
        case .activity(.nowPlaying): CGSize(width: 380, height: 150)
        case .activity(.agentSessions):
            switch agentRows {
            case ...1: CGSize(width: 296, height: 68)
            case 2: CGSize(width: 332, height: 96)
            default: CGSize(width: 360, height: 134)
            }
        case .activity(.calendar): CGSize(width: 360, height: 116)
        case .duo: CGSize(width: 480, height: 124)
        }
    }

    /// The same layout pulled by the fingers.
    func pulled(_ direction: SwipeDirection, by distance: Double) -> IslandLayout {
        var layout = self
        let pull = rubberBand(distance, limit: Motion.pullLimit)
        switch direction {
        case .down:
            layout.contour.bottom += pull * (content == .card ? 0.5 : 0.9)
            layout.widen(by: pull * (content == .card ? 0 : 0.5))
            layout.lift = max(lift, min(pull / 40, 1))
        case .up:
            let room = max(contour.height - 24, 0)
            layout.contour.bottom -= min(pull, room) * (content == .card ? 0.9 : 0.25)
            layout.widen(by: -pull * (content == .card ? 0.35 : 0.6))
        case .left:
            layout.contour.left -= pull * 0.4
        case .right:
            layout.contour.right += pull * 0.4
        }
        return layout
    }

    private mutating func widen(by amount: CGFloat) {
        contour.left -= amount / 2
        contour.right += amount / 2
    }
}
