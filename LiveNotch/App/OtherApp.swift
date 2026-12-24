import AppKit

/// Remembers the app that was in front, to give the keyboard back to it. A background app stays active after its last
/// window goes away, and then the keyboard belongs to nobody.
@MainActor
final class OtherApp {
    private var app: NSRunningApplication?
    private var switches: NSObjectProtocol?

    init() {
        remember(NSWorkspace.shared.frontmostApplication)
        switches = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.remember(app) }
        }
    }

    /// - Parameter window: the one that goes away. While another of ours is open, the keyboard stays with it.
    func comeForward(after window: NSWindow?) {
        guard NSApp.isActive, let app, !app.isTerminated else { return }
        guard !NSApp.windows.contains(where: { $0 is PoliteWindow && $0 !== window && $0.isVisible }) else { return }
        NSApp.yieldActivation(to: app)
        app.activate(from: .current)
    }

    private func remember(_ app: NSRunningApplication?) {
        // Helpers such as the login window come to the front too, but nobody types into them afterwards
        if let app, app != .current, app.activationPolicy == .regular { self.app = app }
    }
}
