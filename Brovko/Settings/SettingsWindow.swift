import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let settings: AppSettings
    private let demo: NotchDemo
    private let keys: MediaKeys
    private var window: NSWindow?
    private var titleUpdate: ObservedUpdate<String>?
    private var otherApp: NSRunningApplication?
    private var appSwitch: NSObjectProtocol?

    init(settings: AppSettings, demo: NotchDemo, keys: MediaKeys) {
        self.settings = settings
        self.demo = demo
        self.keys = keys
        super.init()
        remember(NSWorkspace.shared.frontmostApplication)
        appSwitch = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.remember(app) }
        }
    }

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        // A background app stays behind the others unless it asks to come forward
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    // A background app stays active after its last window goes away, and then the keyboard belongs to nobody
    func windowWillClose(_ notification: Notification) { returnToOtherApp() }
    func windowDidMiniaturize(_ notification: Notification) { returnToOtherApp() }

    private func returnToOtherApp() {
        guard NSApp.isActive, let otherApp, !otherApp.isTerminated else { return }
        NSApp.yieldActivation(to: otherApp)
        otherApp.activate(from: .current)
    }

    private func remember(_ app: NSRunningApplication?) {
        // Helpers such as the login window come to the front too, but nobody types into them afterwards
        if let app, app != .current, app.activationPolicy == .regular { otherApp = app }
    }

    private func makeWindow() -> NSWindow {
        let window = PoliteWindow(
            contentRect: CGRect(origin: .zero, size: SettingsView.size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.delegate = self
        window.isReleasedWhenClosed = false
        // Only so that it can be shorter on a small screen, AppKit fits it there by itself
        window.contentMinSize = CGSize(width: SettingsView.size.width, height: SettingsView.minimumHeight)
        window.contentMaxSize = SettingsView.size
        window.collectionBehavior = .fullScreenNone
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        let content = NSHostingView(
            rootView: SettingsView()
                .environment(settings)
                .environment(demo)
                .environment(keys)
                .localized(by: settings.localizer)
        )
        // Otherwise the hidden title bar would be added to the height of the window
        content.sizingOptions = []
        window.contentView = content
        window.center()
        let localizer = settings.localizer
        titleUpdate = ObservedUpdate { localizer("Brovko Settings") } apply: { [weak window] title in
            window?.title = title
        }
        return window
    }
}
