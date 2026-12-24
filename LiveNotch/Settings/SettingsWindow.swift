import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let settings: AppSettings
    private let demo: NotchDemo
    private let keys: MediaKeys
    private let music: MusicPageModels
    private let agents: AgentCenter
    private let calendar: CalendarModel
    private let notices: NoticeModel
    private let updates: UpdateCenter
    private let route = SettingsRoute()
    private var window: NSWindow?
    private var titleUpdate: ObservedUpdate<String>?
    private var otherApp: NSRunningApplication?
    private var appSwitch: NSObjectProtocol?

    init(
        settings: AppSettings, demo: NotchDemo, keys: MediaKeys, music: MusicPageModels, agents: AgentCenter, calendar: CalendarModel,
        notices: NoticeModel, updates: UpdateCenter
    ) {
        self.settings = settings
        self.demo = demo
        self.keys = keys
        self.music = music
        self.agents = agents
        self.calendar = calendar
        self.notices = notices
        self.updates = updates
        super.init()
        remember(NSWorkspace.shared.frontmostApplication)
        appSwitch = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.remember(app) }
        }
    }

    /// - Parameter page: the page to open. Without it the window comes back as it was left.
    func show(_ page: SettingsPage? = nil) {
        let window = open(page)
        // A background app stays behind the others unless it asks to come forward
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    #if DEBUG
    /// The same without taking the keyboard away from anyone, so that a script can photograph a page.
    func reveal(_ page: SettingsPage?) { open(page).orderFrontRegardless() }
    func close() { window?.close() }

    func scrollToEnd() {
        guard let content = window?.contentView, let page = Self.scrollViews(in: content).max(by: { $0.frame.width < $1.frame.width }) else { return }
        page.documentView?.scroll(NSPoint(x: 0, y: page.documentView?.isFlipped == true ? CGFloat.greatestFiniteMagnitude : 0))
    }

    private static func scrollViews(in view: NSView) -> [NSScrollView] {
        view.subviews.flatMap { ($0 as? NSScrollView).map { [$0] } ?? scrollViews(in: $0) }
    }
    #endif

    private func open(_ page: SettingsPage?) -> NSWindow {
        if let page { route.page = page }
        let window = window ?? makeWindow()
        self.window = window
        return window
    }

    // A background app stays active after its last window goes away, and then the keyboard belongs to nobody
    func windowWillClose(_ notification: Notification) {
        agents.preview(nil)
        returnToOtherApp()
    }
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
            rootView: SettingsView(route: route)
                .environment(settings)
                .environment(demo)
                .environment(calendar)
                .environment(notices)
                .environment(keys)
                .environment(music.music)
                .environment(music.hub)
                .environment(music.automation)
                .environment(agents.model)
                .environment(agents.connection)
                .environment(updates)
                .localized(by: settings.localizer)
        )
        // Otherwise the hidden title bar would be added to the height of the window
        content.sizingOptions = []
        window.contentView = content
        window.center()
        let localizer = settings.localizer
        titleUpdate = ObservedUpdate { localizer("Live Notch Settings") } apply: { [weak window] title in
            window?.title = title
        }
        return window
    }
}
