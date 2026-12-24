import AppKit
import LiveNotchCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private var settingsWindow: SettingsWindow?
    private var introduction: IntroductionWindow?
    private var menu: AppMenu?
    private var statusItem: StatusItem?
    private var center: IslandCenter?
    private var indicators: IndicatorCenter?
    private var music: MusicCenter?
    private var hub: MediaHub?
    private var agents: AgentCenter?
    private var battery: BatteryCenter?
    private var devices: DeviceCenter?
    private var focus: FocusCenter?
    private var calendar: CalendarCenter?
    private var lockScreen: LockScreenCenter?
    private var updates: UpdateCenter?
    #if DEBUG
    private var debugPanel: DebugPanel?
    private var debugRemote: DebugRemote?
    #endif

    func applicationDidFinishLaunching(_ notification: Notification) {
        let show: @MainActor (HUD, Double) -> Void = { [weak self] hud, seconds in
            self?.center?.send(.overlay(.hud(hud), seconds: seconds))
        }
        let keys = MediaKeys()
        let notices = NoticeModel(settings: settings)
        let battery = BatteryCenter(settings: settings, model: notices) { [weak self] event in self?.center?.send(event) }
        self.battery = battery
        let devices = DeviceCenter(settings: settings, model: notices) { [weak self] event in self?.center?.send(event) }
        self.devices = devices
        let focus = FocusCenter(settings: settings, model: notices) { [weak self] event in self?.center?.send(event) }
        self.focus = focus
        let calendar = CalendarCenter(settings: settings, notices: notices) { [weak self] event in self?.center?.send(event) }
        self.calendar = calendar
        let demo = NotchDemo(
            play: { [weak self] kind in self?.center?.play(kind) }, show: show,
            tell: { [settings] kind in
                switch kind {
                case .battery: battery.demonstrate()
                case .device: devices.demonstrate(settings.localizer("Headphones"))
                case .focus: focus.demonstrate()
                case .calendar: calendar.demonstrate(settings.localizer("Meeting"))
                }
            }
        )
        let automation = Automation()
        let messages = PlayerMessages()
        let hub = MediaHub(settings: settings, messages: messages, automation: automation)
        self.hub = hub
        #if DEBUG
        let fakePlayer = UserDefaults.standard.bool(forKey: "fakePlayer") ? FakePlayer() : nil
        let source: any MediaSource = fakePlayer ?? hub
        #else
        let source: any MediaSource = hub
        #endif
        let music = MusicCenter(
            settings: settings, source: source, extras: TrackExtras(automation: automation, messages: messages),
            send: { [weak self] event in self?.center?.send(event) },
            isWatched: { [weak self] in self?.center?.islands.contains { $0.model.state.cardPage?.shows(.nowPlaying) == true } == true },
            skipsChanged: { [weak self] skips in self?.center?.skips = skips }
        )
        self.music = music
        let lockScreen = LockScreenCenter(settings: settings, music: music.model)
        self.lockScreen = lockScreen
        let agents = AgentCenter(
            settings: settings,
            isQuiet: { [settings] in !settings.preferences.focus.allows(\.allowsAgents, during: notices.focus) },
            send: { [weak self] event in self?.center?.send(event) }
        )
        self.agents = agents
        let updates = UpdateCenter(settings: settings)
        self.updates = updates
        let otherApp = OtherApp()
        let introduction = IntroductionWindow(settings: settings, keys: keys, agents: agents, calendar: calendar.model, otherApp: otherApp) { [weak self] in
            self?.center?.play(.open)
        }
        self.introduction = introduction
        let settingsWindow = SettingsWindow(
            settings: settings, demo: demo, keys: keys, music: MusicPageModels(music: music.model, hub: hub, automation: automation),
            agents: agents, calendar: calendar.model, notices: notices, updates: updates, introduction: introduction, otherApp: otherApp
        )
        let menu = AppMenu(settings: settings, updates: updates) { settingsWindow.show($0) }
        let center = IslandCenter(
            settings: settings, music: music.model, agents: agents.model, calendar: calendar.model, notices: notices, menu: menu
        ) { settingsWindow.show() }
        center.sightChanged = { agents.isInSight = $0 }
        self.settingsWindow = settingsWindow
        self.menu = menu
        self.center = center
        statusItem = StatusItem(menu: menu, settings: settings)
        NSApp.mainMenu = menu.makeMainMenu()
        #if DEBUG
        let debugPanel = DebugPanel(center: center, keys: keys, demo: demo)
        self.debugPanel = debugPanel
        debugRemote = DebugRemote(
            settings: settings, center: center, settingsWindow: settingsWindow, introduction: introduction, player: fakePlayer, agents: agents,
            battery: battery, devices: devices, focus: focus, calendar: calendar, lockScreen: lockScreen, updates: updates
        )
        menu.extras = [AppMenu.Extra(title: "Debug") { debugPanel.show() }]
        if UserDefaults.standard.bool(forKey: "showDebug") { debugPanel.show() }
        #endif
        center.start()
        let indicators = IndicatorCenter(settings: settings, keys: keys, show: show)
        self.indicators = indicators
        indicators.start()
        music.start()
        agents.start()
        battery.start()
        devices.start()
        focus.start()
        calendar.start()
        updates.start()
        if !settings.preferences.isIntroduced { introduction.show() }
        #if DEBUG
        // Not offered to anybody yet: only a copy started with "-lockScreen YES" has it
        if UserDefaults.standard.bool(forKey: "lockScreen") { lockScreen.start() }
        #endif
    }

    func applicationWillTerminate(_ notification: Notification) {
        music?.stop()
        agents?.stop()
        battery?.stop()
        devices?.stop()
        focus?.stop()
        calendar?.stop()
        lockScreen?.stop()
        updates?.stop()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        // macOS also reopens the app in the background, to run its Focus filter for one. A person brings it forward.
        guard NSApp.isActive else { return false }
        // While paused there is nothing on the notch, and the icon may be hidden behind a crowded menu bar
        settings.isPaused = false
        settingsWindow?.show()
        return false
    }
}
