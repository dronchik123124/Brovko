import AppKit
import BrovkoCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private var settingsWindow: SettingsWindow?
    private var menu: AppMenu?
    private var statusItem: StatusItem?
    private var center: IslandCenter?
    private var indicators: IndicatorCenter?
    #if DEBUG
    private var debugPanel: DebugPanel?
    private var debugRemote: DebugRemote?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        let show: @MainActor (HUD, Double) -> Void = { [weak self] hud, seconds in
            self?.center?.send(.overlay(.hud(hud), seconds: seconds))
        }
        let keys = MediaKeys()
        let demo = NotchDemo(play: { [weak self] kind in self?.center?.play(kind) }, show: show)
        let settingsWindow = SettingsWindow(settings: settings, demo: demo, keys: keys)
        let menu = AppMenu(settings: settings) { settingsWindow.show() }
        let center = IslandCenter(settings: settings, menu: menu) { settingsWindow.show() }
        self.settingsWindow = settingsWindow
        self.menu = menu
        self.center = center
        statusItem = StatusItem(menu: menu, settings: settings)
        NSApp.mainMenu = menu.makeMainMenu()
        #if DEBUG
        let debugPanel = DebugPanel(center: center, keys: keys)
        self.debugPanel = debugPanel
        debugRemote = DebugRemote(center: center, settingsWindow: settingsWindow)
        menu.extras = [AppMenu.Extra(title: "Debug") { debugPanel.show() }]
        if UserDefaults.standard.bool(forKey: "showDebug") { debugPanel.show() }
        #endif
        center.start()
        let indicators = IndicatorCenter(settings: settings, keys: keys, show: show)
        self.indicators = indicators
        indicators.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // While paused there is nothing on the notch, and the icon may be hidden behind a crowded menu bar
        settings.isPaused = false
        settingsWindow?.show()
        return false
    }
}
