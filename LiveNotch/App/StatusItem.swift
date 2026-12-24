import AppKit

@MainActor
final class StatusItem: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu: AppMenu
    private var pauseUpdate: ObservedUpdate<Bool>?

    init(menu: AppMenu, settings: AppSettings) {
        self.menu = menu
        super.init()
        item.button?.image = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Live Notch")
        let list = NSMenu()
        list.delegate = self
        item.menu = list
        pauseUpdate = ObservedUpdate { settings.isPaused } apply: { [weak self] isPaused in
            self?.item.button?.appearsDisabled = isPaused
        }
    }

    func menuNeedsUpdate(_ list: NSMenu) {
        menu.fill(list)
    }
}
