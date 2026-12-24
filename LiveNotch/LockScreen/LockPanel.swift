import AppKit
import LiveNotchCore
import SwiftUI

/// A small window on the lock screen. It takes clicks and never the keyboard, which belongs to the password.
final class LockPanel: NSPanel {
    private var space: OwnSpace?

    init(_ content: some View, on screen: NSScreen) {
        super.init(
            contentRect: LockLayout.frame(on: screen.frame), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
        let host = FirstMouseHost(rootView: content)
        host.sizingOptions = []
        contentView = host
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// False when this macOS has no way to the lock screen. The window does not come up then.
    func show() -> Bool {
        guard let space = OwnSpace(level: OwnSpace.aboveTheLockScreen) else { return false }
        self.space = space
        alphaValue = 0
        orderFrontRegardless()
        space.take(self)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Motion.fade
            animator().alphaValue = 1
        }
        return true
    }

    func remove() {
        orderOut(nil)
        space?.close()
        space = nil
        close()
    }
}
