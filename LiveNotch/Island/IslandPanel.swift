import AppKit
import LiveNotchCore

/// The window of one island. It is always as large as the largest card and never moves or resizes,
/// only the drawing inside does. Empty parts let clicks through by themselves, but only while nobody
/// assigns `ignoresMouseEvents`: after `false` the whole window would catch them for good.
final class IslandPanel: NSPanel {
    private let space: IslandSpace?
    private var isKeyboardAllowed = false
    private var isFaded = false
    var escapePressed: (() -> Void)?
    var menuRequested: ((NSPoint) -> Void)?
    /// Gets the touches that are for the island and not for a list inside it.
    var scrolled: ((NSEvent) -> Void)?

    private var router: TouchRouter?
    /// The start of a touch, while it is not clear yet whose it is.
    private var held: [NSEvent] = []
    private weak var list: NSScrollView?

    /// - Parameter isTransient: whether macOS should hide the window in Mission Control. In a Space of our own it cannot.
    init(frame: CGRect, space: IslandSpace?, isTransient: Bool) {
        self.space = space
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(NSWindow.Level.statusBar.rawValue + 1)
        // Has to be decided before the panel is shown for the first time, later changes are ignored
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, isTransient ? .transient : .stationary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { isKeyboardAllowed }
    override var canBecomeMain: Bool { false }

    /// Without this AppKit would push the window down, below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func orderFrontRegardless() {
        super.orderFrontRegardless()
        space?.take(self)
    }

    /// Takes the window away as a whole, or back, whatever is drawn in it.
    func fade(_ isOut: Bool) {
        guard isOut != isFaded else { return }
        isFaded = isOut
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.05
            animator().alphaValue = isOut ? 0 : 1
        }
    }

    func takeKeyboard() {
        isKeyboardAllowed = true
        makeKey()
    }

    func releaseKeyboard() {
        isKeyboardAllowed = false
        guard isKeyWindow else { return }
        // The app in front never stopped being active, so its window gets the keyboard back at once,
        // unless AppKit finds another window of ours that would like to have it
        PoliteWindow.isKeyboardLeaving = !NSApp.isActive
        orderOut(nil)
        orderFrontRegardless()
        PoliteWindow.isKeyboardLeaving = false
    }

    /// The menu belongs to the whole island. Taken here and not in a view, because SwiftUI counts a Control-click
    /// as a normal one even when its host keeps the event to itself.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .scrollWheel { return scroll(with: event) }
        let isForMenu = event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        // Over the shadow beside the island only the container answers, and there is no menu for it
        let view = isForMenu ? contentView?.hitTest(event.locationInWindow) : nil
        guard view != nil, view !== contentView else { return super.sendEvent(event) }
        menuRequested?(event.locationInWindow)
    }

    /// A scroll view takes every touch above it, even one it has no use for, and no swipe would get past a list.
    /// AppKit can pass such touches on by itself, but the scroll view of SwiftUI loses the middle of them.
    private func scroll(with event: NSEvent) {
        if event.phase == .mayBegin || event.phase == .began {
            // Fingers that rest before they move have already reported that, and it is a part of the same touch
            if held.last?.phase != .mayBegin { held = [] }
            let view = contentView?.hitTest(event.locationInWindow)
            list = view as? NSScrollView ?? view?.enclosingScrollView
            // Over the shadow beside the island only the container answers, and such a touch is nobody's
            router = view == nil || view === contentView ? nil : TouchRouter(hasList: list != nil)
        }
        // A wheel of a mouse has no phases, and its steps are too rough for swipes
        let isWheel = event.phase.isEmpty && event.momentumPhase.isEmpty
        guard router != nil, !isWheel else { return super.sendEvent(event) }
        held.append(event)
        let isLast = event.phase == .ended || event.phase == .cancelled
        let owner = router?.move(dx: event.scrollingDeltaX, dy: event.scrollingDeltaY, isLast: isLast) {
            list?.hasMore(towards: $0) == true
        }
        guard let owner else { return }
        let events = held
        held = []
        for event in events {
            switch owner {
            case .list: super.sendEvent(event)
            case .island: scrolled?(event)
            }
        }
    }

    override func cancelOperation(_ sender: Any?) { escapePressed?() }
}

private extension NSScrollView {
    /// - Parameter dy: as in an event, above zero it shows what lies above.
    func hasMore(towards dy: Double) -> Bool {
        let whole = contentView.documentRect, seen = contentView.documentVisibleRect
        // Less than a point is only rounding
        return (dy > 0 ? seen.minY - whole.minY : whole.maxY - seen.maxY) > 1
    }
}

/// A normal window that does not catch the keyboard on its way from the island back to another app.
final class PoliteWindow: NSWindow {
    static var isKeyboardLeaving = false

    override var canBecomeKey: Bool { !Self.isKeyboardLeaving && super.canBecomeKey }
}
