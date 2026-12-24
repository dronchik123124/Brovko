import AppKit

/// The menu behind the menu bar icon and the right click on the notch.
@MainActor
final class AppMenu: NSObject, NSMenuItemValidation {
    struct Extra {
        var title: String
        var run: @MainActor () -> Void
    }

    /// Items that exist only in some builds, such as the debug panel.
    var extras: [Extra] = []

    private let settings: AppSettings
    private let updates: UpdateCenter
    private let openSettings: @MainActor (SettingsPage?) -> Void

    init(settings: AppSettings, updates: UpdateCenter, openSettings: @escaping @MainActor (SettingsPage?) -> Void) {
        self.settings = settings
        self.updates = updates
        self.openSettings = openSettings
    }

    /// Built anew every time, so the language and the pause are always current.
    func fill(_ menu: NSMenu) {
        let localizer = settings.localizer
        menu.removeAllItems()
        menu.addItem(item(localizer("Settings..."), #selector(showSettings), key: ","))
        let update: LocalizedStringResource = updates.newer.map { "Update to \($0.version.description)..." } ?? "Check for Updates..."
        menu.addItem(item(localizer(update), #selector(showUpdates)))
        menu.addItem(item(localizer(settings.isPaused ? "Resume Live Notch" : "Pause Live Notch"), #selector(togglePause)))
        for (index, extra) in extras.enumerated() {
            let entry = item(extra.title, #selector(runExtra))
            entry.tag = index
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        menu.addItem(item(localizer("Quit Live Notch"), #selector(quit), key: "q"))
    }

    func popUp(at point: NSPoint, in view: NSView) {
        let menu = NSMenu()
        fill(menu)
        menu.popUp(positioning: nil, at: point, in: view)
    }

    /// A background app never shows its main menu, but without one the usual shortcuts do nothing in its windows.
    func makeMainMenu() -> NSMenu {
        let list = NSMenu()
        list.addItem(item("", #selector(showSettings), key: ","))
        list.addItem(NSMenuItem(title: "", action: #selector(NSWindow.performClose), keyEquivalent: "w"))
        list.addItem(NSMenuItem(title: "", action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m"))
        list.addItem(item("", #selector(quit), key: "q"))
        let top = NSMenuItem()
        top.submenu = list
        let bar = NSMenu()
        bar.addItem(top)
        return bar
    }

    /// While the card has the keyboard another app is in front, and Cmd+Q is meant for that one.
    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.menu?.supermenu !== NSApp.mainMenu || NSApp.isActive
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func showSettings() { openSettings(nil) }
    @objc private func showUpdates() {
        openSettings(.about)
        if updates.newer == nil { Task { await updates.check() } }
    }
    @objc private func togglePause() { settings.isPaused.toggle() }
    @objc private func runExtra(_ sender: NSMenuItem) { extras[sender.tag].run() }
    @objc private func quit() { NSApp.terminate(nil) }
}
