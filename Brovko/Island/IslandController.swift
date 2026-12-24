import AppKit
import BrovkoCore

/// Everything the settings say about how an island looks and behaves.
struct IslandStyle: Equatable {
    var motion = Motion()
    var rules = IslandRules()
    var maximumWing: CGFloat = 40
    var hasOutline = true
    var hasHaptics = true
    var hasNaturalSwipes = true
    var hidesFromCapture = false
    var indicators: [HUD.Kind: IndicatorLook] = [:]
}

/// One island on one screen. Joins the state machine, the springs, the window and the pointer.
@MainActor
final class IslandController {
    let model: IslandModel
    private(set) var geometry: NotchGeometry
    private(set) var presentation: IslandPresentation
    /// Frames drawn since launch, for the debug panel.
    private(set) var drawnFrames = 0

    private let panel: IslandPanel
    private let view: IslandView
    private let content = IslandContent()
    private let menu: AppMenu
    private let haptics = Haptics()
    private var style: IslandStyle
    private var swipes = SwipeRecognizer()

    private var driver: FrameDriver?
    private var pointerMoves: EventMonitor?
    private var clicksElsewhere: EventMonitor?
    private var occlusion: NSObjectProtocol?
    private var hiddenCheck: Task<Void, Never>?

    init(
        state: IslandState, geometry: NotchGeometry, style: IslandStyle, hidesInMissionControl: Bool,
        localizer: Localizer, menu: AppMenu, openSettings: @escaping () -> Void
    ) {
        model = IslandModel(state: state)
        self.geometry = geometry
        self.style = style
        self.menu = menu
        let layout = IslandLayout(state: state, geometry: geometry, maximumWing: style.maximumWing)
        presentation = IslandPresentation(layout: layout, motion: style.motion)
        panel = IslandPanel(frame: geometry.windowFrame(canvas: IslandLayout.canvas), hidesInMissionControl: hidesInMissionControl)
        view = IslandView(
            compact: CompactContent().environment(content).localized(by: localizer),
            overlay: OverlayContent().environment(content).localized(by: localizer),
            card: CardContent().environment(content).localized(by: localizer),
            row: IndicatorRow().environment(content).localized(by: localizer)
        )
        // The window may reach over the top edge of the screen, the view always starts at the edge
        let root = NSView()
        root.addSubview(view)
        panel.contentView = root
        panel.sharingType = style.hidesFromCapture ? .none : .readOnly

        content.looks = style.indicators
        model.rules = style.rules
        model.stateChanged = { [unowned self] old, new in follow(old, new) }
        model.perform = { [unowned self] effect in perform(effect) }
        content.clicked = { [unowned self] in click() }
        content.openSettings = { [unowned self] in
            model.send(.clickedOutside)
            openSettings()
        }
        view.clicked = { [unowned self] in click() }
        view.scrolled = { [unowned self] event in swipe(with: event) }
        view.pointerCameClose = { [unowned self] in
            pointerMoves?.run(true)
            followPointer()
        }
        panel.escapePressed = { [unowned self] in model.send(.escapePressed) }
        panel.menuRequested = { [unowned self] point in menu.popUp(at: view.convert(point, from: nil), in: view) }

        driver = FrameDriver(view: view) { [unowned self] time in step(by: time) }
        pointerMoves = EventMonitor([.mouseMoved, .leftMouseDragged, .leftMouseUp]) { [unowned self] _ in followPointer() }
        clicksElsewhere = EventMonitor([.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [unowned self] event in
            if event.window !== panel { model.send(.clickedOutside) }
        }
        occlusion = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main
        ) { [unowned self] _ in MainActor.assumeIsolated { finishIfHidden() } }

        view.draw(presentation.frame, outline: style.hasOutline)
        panel.orderFrontRegardless()
        watchForPointer()
        startMoving()
    }

    func close() {
        model.stop()
        model.stateChanged = nil
        driver?.stop()
        hiddenCheck?.cancel()
        pointerMoves?.run(false)
        clicksElsewhere?.run(false)
        if let occlusion { NotificationCenter.default.removeObserver(occlusion) }
        panel.releaseKeyboard()
        panel.close()
    }

    func apply(_ style: IslandStyle, geometry: NotchGeometry) {
        let old = (self.style, self.geometry)
        self.style = style
        self.geometry = geometry
        model.rules = style.rules
        if style.indicators != old.0.indicators { content.looks = style.indicators }
        if style.hidesFromCapture != old.0.hidesFromCapture { panel.sharingType = style.hidesFromCapture ? .none : .readOnly }
        if geometry != old.1 { panel.setFrame(geometry.windowFrame(canvas: IslandLayout.canvas), display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
        if geometry != old.1 || style.maximumWing != old.0.maximumWing {
            let next = layout(for: model.state)
            content.show(model.state, in: next)
            move(to: next, as: .hoverOut)
        } else {
            view.draw(presentation.frame, outline: style.hasOutline)
        }
    }

    private func layout(for state: IslandState) -> IslandLayout {
        IslandLayout(state: state, geometry: geometry, maximumWing: style.maximumWing)
    }

    private func follow(_ old: IslandState, _ new: IslandState) {
        let next = layout(for: new)
        content.show(new, in: next)
        presentation.setLevel(of: new.overlay)
        clicksElsewhere?.run(new.openness == .open)
        if new.openness != .closed { pointerMoves?.run(true) }
        if next != presentation.layout {
            move(to: next, as: Motion.Move(from: old, to: new))
        } else {
            startMoving()
        }
    }

    private func move(to layout: IslandLayout, as move: Motion.Move) {
        let middle = view.bounds.midX
        let frame = layout.contentFrame.offsetBy(dx: middle, dy: 0)
        switch layout.content {
        case .none: break
        case .compact: view.compact.place(at: frame)
        case .overlay: view.overlay.place(at: frame)
        case .card: view.card.place(at: frame)
        }
        if let row = layout.row { view.row.place(at: row.offsetBy(dx: middle, dy: 0)) }
        presentation.move(to: layout, as: move, motion: style.motion)
        watchForPointer()
        startMoving()
    }

    /// The second click of a double click belongs to the first one. It may land on a card that has only just
    /// opened, and nobody meant to give the keyboard to that.
    private func click() {
        let wasOpen = model.state.openness == .open
        if let event = NSApp.currentEvent, [.leftMouseDown, .leftMouseUp].contains(event.type) {
            if event.clickCount > 1 { return }
            welcomePointer()
        }
        // A pointer that has just come back may have opened the card by itself, and that is enough
        if wasOpen || model.state.openness != .open { model.send(.clicked) }
    }

    /// A click or a swipe proves that the pointer is here, even if its way in went unnoticed on a busy Mac.
    /// Without this nobody would see it leave, and the card would stay open.
    private func welcomePointer() {
        if !model.state.isPointerInside { model.send(.pointerEntered) }
    }

    private func perform(_ effect: IslandEffect) {
        switch effect {
        case .haptic(let haptic):
            if style.hasHaptics { haptics.play(haptic) }
        case .takeKeyboard:
            panel.takeKeyboard()
        case .releaseKeyboard:
            panel.releaseKeyboard()
        case .push(let limit):
            presentation.push(limit)
            startMoving()
        case .pulse:
            presentation.pulse()
            startMoving()
        case .skipTrack, .recallSessions, .startTimer, .cancelTimer:
            break
        }
    }

    private func swipe(with event: NSEvent) {
        guard let sample = SwipeRecognizer.Sample(event, isNatural: style.hasNaturalSwipes) else { return }
        let state = model.state
        let rules = model.rules
        switch swipes.handle(sample, accepts: { state.responds(to: $0, rules: rules) }) {
        case .ignored: return
        case .dragging(let direction, let distance): presentation.pull(direction, by: distance)
        case .released: presentation.release()
        case .swiped(let direction):
            welcomePointer()
            model.send(.swiped(direction))
            presentation.release()
        }
        startMoving()
    }

    private func watchForPointer() {
        let zone = PointerRegion(drawn: presentation.layout.contour, layout: presentation.layout).wakeZone
        view.watchForPointer(in: zone)
        // The documentation promises no report when the zone appears under a pointer that is already there
        if zone.contains(pointer) { pointerMoves?.run(true) }
    }

    /// Where the pointer is, counted from the middle of the top edge of the screen.
    private var pointer: CGPoint {
        let mouse = NSEvent.mouseLocation
        return CGPoint(x: mouse.x - geometry.anchor.x, y: geometry.anchor.y - mouse.y)
    }

    private func followPointer() {
        let point = pointer
        let region = PointerRegion(drawn: presentation.frame.contour, layout: presentation.layout)
        let wasInside = model.state.isPointerInside
        let isInside = region.contains(point, wasInside: wasInside)

        if isInside, !wasInside {
            // A window or a selection that is being dragged past the camera is not a visit
            if NSEvent.pressedMouseButtons == 0 { model.send(.pointerEntered) }
        } else if !isInside {
            if wasInside { model.send(.pointerExited) }
        }

        // Right after the card closes the pointer may still turn around and open it again
        let isDone = model.state.openness == .closed && !model.state.canReopen
        if isDone, region.isFar(point) { pointerMoves?.run(false) }
    }

    private func startMoving() {
        driver?.start()
        finishIfHidden()
    }

    /// Nobody calls back for the frames of a window that is out of sight, so its motion would hang halfway.
    /// The panel also disappears for a few milliseconds when it hands the keyboard back, and that does not count.
    private func finishIfHidden() {
        guard !isVisible, hiddenCheck == nil else { return }
        hiddenCheck = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard let self, !Task.isCancelled else { return }
            hiddenCheck = nil
            if !isVisible { finish() }
        }
    }

    private var isVisible: Bool { panel.occlusionState.contains(.visible) }

    private func finish() {
        driver?.pause()
        presentation.finish()
        _ = step(by: 0)
    }

    private func step(by time: Double) -> Bool {
        presentation.advance(by: time)
        let frame = presentation.frame
        content.follow(frame)
        view.draw(frame, outline: style.hasOutline)
        drawnFrames += 1
        // The shape has just moved under a pointer that may be standing still
        if pointerMoves?.isRunning == true { followPointer() }
        guard !presentation.isMoving else { return true }
        view.settle()
        content.forgetHidden(in: presentation.layout)
        return false
    }
}

extension SwipeRecognizer.Sample {
    init?(_ event: NSEvent, isNatural: Bool) {
        let phase: SwipeRecognizer.Phase
        if !event.momentumPhase.isEmpty {
            phase = .momentum
        } else if event.phase.contains(.began) {
            phase = .began
        } else if event.phase.contains(.changed) {
            phase = .changed
        } else if event.phase.contains(.ended) {
            phase = .ended
        } else if event.phase.contains(.cancelled) {
            phase = .cancelled
        } else {
            return nil
        }
        // Scrolling can be natural or not in System Settings, so first get back to what the fingers did
        let fingers = event.isDirectionInvertedFromDevice ? 1.0 : -1.0
        let sign = fingers * (isNatural ? 1 : -1)
        self.init(phase: phase, dx: event.scrollingDeltaX * sign, dy: event.scrollingDeltaY * sign, time: event.timestamp)
    }
}
