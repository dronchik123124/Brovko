import AppKit
import BrovkoCore

/// The window of one island. It is always as large as the largest card and never moves or resizes,
/// only the drawing inside does. Empty parts let clicks through by themselves, but only while nobody
/// assigns `ignoresMouseEvents`: after `false` the whole window would catch them for good.
final class IslandPanel: NSPanel {
    private var isKeyboardAllowed = false
    var escapePressed: (() -> Void)?
    var menuRequested: ((NSPoint) -> Void)?

    init(frame: CGRect, hidesInMissionControl: Bool) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(NSWindow.Level.statusBar.rawValue + 1)
        // Has to be decided before the panel is shown for the first time, later changes are ignored
        collectionBehavior = [
            .canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, hidesInMissionControl ? .transient : .stationary,
        ]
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
        let isForMenu = event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        guard isForMenu, contentView?.hitTest(event.locationInWindow) != nil else { return super.sendEvent(event) }
        menuRequested?(event.locationInWindow)
    }

    override func cancelOperation(_ sender: Any?) { escapePressed?() }
}

/// A normal window that does not catch the keyboard on its way from the island back to another app.
final class PoliteWindow: NSWindow {
    static var isKeyboardLeaving = false

    override var canBecomeKey: Bool { !Self.isKeyboardLeaving && super.canBecomeKey }
}
