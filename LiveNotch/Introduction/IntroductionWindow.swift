import AppKit
import LiveNotchCore
import SwiftUI

/// The window of the first launch, a small screen with a notch of its own. At the end it flies into the real one.
@MainActor
final class IntroductionWindow: NSObject, NSWindowDelegate, Observable {
    private let settings: AppSettings
    private let keys: MediaKeys
    private let agents: AgentCenter
    private let calendar: CalendarModel
    private let otherApp: OtherApp
    private let finished: () -> Void
    private var window: NSWindow?
    private var introduction: Introduction?
    private var titleUpdate: ObservedUpdate<String>?
    private var isLeaving = false
    private lazy var events = EventMonitor([.mouseMoved, .leftMouseDragged, .leftMouseDown, .scrollWheel]) { [unowned self] in follow($0) }

    /// - Parameter finished: called when the person goes through to the end, once the window is gone.
    init(
        settings: AppSettings, keys: MediaKeys, agents: AgentCenter, calendar: CalendarModel, otherApp: OtherApp, finished: @escaping () -> Void
    ) {
        self.settings = settings
        self.keys = keys
        self.agents = agents
        self.calendar = calendar
        self.otherApp = otherApp
        self.finished = finished
    }

    func show() {
        let window = open()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    #if DEBUG
    /// The same without taking the keyboard away from anyone, so that a script can photograph a page.
    func reveal(_ page: Introduction.Page) {
        open().orderFrontRegardless()
        introduction?.turn(to: page)
    }

    /// Two fingers on the notch of the window, without the real trackpad.
    func swipe(_ direction: SwipeDirection) {
        let step = switch direction {
        case .up: CGSize(width: 0, height: -6)
        case .down: CGSize(width: 0, height: 6)
        case .left: CGSize(width: -6, height: 0)
        case .right: CGSize(width: 6, height: 0)
        }
        Task {
            introduction?.pointerMoved(to: CGPoint(x: 20, y: 16))
            try? await Task.sleep(for: .milliseconds(400))
            for number in 0...14 {
                let phase: SwipeRecognizer.Phase = number == 0 ? .began : number == 14 ? .ended : .changed
                introduction?.scrolled(SwipeRecognizer.Sample(phase: phase, dx: step.width, dy: step.height, time: ProcessInfo.processInfo.systemUptime))
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }
    #endif

    func finish() {
        guard let window, let content = window.contentView, !isLeaving else { return }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion, let screen = window.screen, let layer = content.layer else {
            window.close()
            return finished()
        }
        isLeaving = true
        window.hasShadow = false
        // Both belong to the frame of the window, which does not shrink together with the picture
        window.standardWindowButton(.closeButton)?.isHidden = true
        layer.cornerRadius = 14
        layer.masksToBounds = true
        let time = 0.5
        let curve = CAMediaTimingFunction(controlPoints: 0.55, 0, 0.85, 0.35)
        let scale = 0.2
        let size = content.bounds.size

        // It shrinks towards the middle of its top edge, while that edge goes to the middle of the top of the screen
        let shift = CATransform3DMakeTranslation(size.width / 2 * (1 - scale), size.height * (1 - scale), 0)
        let shrink = CABasicAnimation(keyPath: "transform")
        shrink.toValue = CATransform3DScale(shift, scale, scale, 1)
        shrink.duration = time
        shrink.timingFunction = curve
        shrink.fillMode = .forwards
        shrink.isRemovedOnCompletion = false
        layer.add(shrink, forKey: "leaving")

        var frame = window.frame
        frame.origin = CGPoint(x: screen.frame.midX - frame.width / 2, y: screen.frame.maxY - frame.height)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = time
            context.timingFunction = curve
            window.animator().setFrame(frame, display: false)
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                window.close()
                self?.finished()
            }
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = time
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.8, 0, 1, 0.6)
            window.animator().alphaValue = 0
        }
    }

    func windowWillClose(_ notification: Notification) {
        settings.preferences.isIntroduced = true
        events.run(false)
        introduction?.stop()
        otherApp.comeForward(after: window)
        introduction = nil
        titleUpdate = nil
        window = nil
        isLeaving = false
    }

    private func open() -> NSWindow {
        if let window { return window }
        let window = makeWindow()
        self.window = window
        events.run(true)
        return window
    }

    private func follow(_ event: NSEvent) {
        guard let window, let introduction else { return }
        if event.type == .scrollWheel {
            if event.window === window, let sample = SwipeRecognizer.Sample(event, isNatural: true) { introduction.scrolled(sample) }
            return
        }
        let mouse = NSEvent.mouseLocation
        introduction.pointerMoved(to: CGPoint(x: mouse.x - window.frame.midX, y: window.frame.maxY - mouse.y))
        if event.type == .leftMouseDown, event.window === window { introduction.clicked() }
    }

    private func makeWindow() -> NSWindow {
        let introduction = Introduction(
            settings: settings, characters: agents.model.characters, reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        )
        self.introduction = introduction
        let window = PoliteWindow(
            contentRect: CGRect(origin: .zero, size: IntroductionView.size), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false
        )
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.collectionBehavior = .fullScreenNone
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        // The sheets and the explanations over it take the look from here
        window.appearance = NSAppearance(named: .darkAqua)
        let content = NSHostingView(
            rootView: IntroductionView(introduction: introduction) { [weak self] in self?.finish() } close: { [weak window] in window?.close() }
                .environment(settings)
                .environment(keys)
                .environment(calendar)
                .environment(agents.model)
                .environment(agents.connection)
                .localized(by: settings.localizer)
        )
        content.sizingOptions = []
        window.contentView = content
        window.center()
        let localizer = settings.localizer
        titleUpdate = ObservedUpdate { localizer("Introduction") } apply: { [weak window] title in window?.title = title }
        return window
    }
}
