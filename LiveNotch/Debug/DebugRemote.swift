#if DEBUG
import LiveNotchCore
import Foundation

/// Lets a script do what the buttons of the debug panel do, so a movement can be filmed at an exact moment.
/// Send a distributed notification named "LiveNotch.debug" with a command as its object, for example "volume 0.6".
/// Every running copy hears it. One started with "-debugChannel name" listens to that name instead.
@MainActor
final class DebugRemote {
    private let settings: AppSettings
    private let center: IslandCenter
    private let settingsWindow: SettingsWindow
    private let introduction: IntroductionWindow
    private let player: FakePlayer?
    private let agents: AgentCenter
    private let battery: BatteryCenter
    private let devices: DeviceCenter
    private let focus: FocusCenter
    private let calendar: CalendarCenter
    private let lockScreen: LockScreenCenter
    private let updates: UpdateCenter
    private var gadgets: [String: DeviceSighting] = [:]
    private var observer: NSObjectProtocol?

    init(
        settings: AppSettings, center: IslandCenter, settingsWindow: SettingsWindow, introduction: IntroductionWindow, player: FakePlayer?,
        agents: AgentCenter, battery: BatteryCenter, devices: DeviceCenter, focus: FocusCenter, calendar: CalendarCenter,
        lockScreen: LockScreenCenter, updates: UpdateCenter
    ) {
        self.settings = settings
        self.center = center
        self.settingsWindow = settingsWindow
        self.introduction = introduction
        self.player = player
        self.agents = agents
        self.battery = battery
        self.devices = devices
        self.focus = focus
        self.calendar = calendar
        self.lockScreen = lockScreen
        self.updates = updates
        let channel = UserDefaults.standard.string(forKey: "debugChannel") ?? "LiveNotch.debug"
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name(channel), object: nil, queue: .main
        ) { [weak self] note in
            let command = note.object as? String ?? ""
            MainActor.assumeIsolated { self?.run(command.split(separator: " ").map(String.init)) }
        }
    }

    private func run(_ words: [String]) {
        guard let name = words.first else { return }
        let word = words.dropFirst().first ?? ""
        let number = Double(word)
        switch name {
        case "volume", "brightness", "keyboardLight":
            let hud = HUD(
                kind: HUD.Kind(rawValue: name)!, level: number ?? 0.5, isMuted: words.contains("muted"),
                output: words.compactMap(SoundOutput.init(rawValue:)).first ?? .speaker,
                limit: words.contains("upper") ? .upper : words.contains("lower") ? .lower : nil
            )
            center.send(.overlay(.hud(hud), seconds: 1.5))
        case "pause": settings.isPaused = word != "off"
        case "video": center.send(.video(word != "off"))
        case "renew": center.renew()
        case "space": center.renewSpace()
        case "menu": center.islands.first?.playMenu(seconds: number ?? 1.5)
        case "settings" where word == "end": settingsWindow.scrollToEnd()
        case "settings": word == "close" ? settingsWindow.close() : settingsWindow.reveal(SettingsPage(rawValue: word))
        case "slowdown": IslandClock.shared.slowdown = number ?? 1
        case "start": ActivityKind(rawValue: word).map { center.send(.activityStarted($0)) }
        case "end": ActivityKind(rawValue: word).map { center.send(.activityEnded($0)) }
        case "click": center.send(.clicked)
        case "close": center.send(.clickedOutside)
        case "peek": center.send(.overlay(.peek(.nowPlaying), seconds: number ?? 2))
        case "swipe": SwipeDirection(rawValue: word).map { center.send(.swiped($0)) }
        case "player": player?.run(word, number: words.dropFirst(2).first.flatMap(Double.init))
        case "mouse": center.islands.first?.playMouse(words.dropFirst().compactMap(Double.init))
        case "hooks": changeHooks(word)
        case "agentPreview":
            switch word {
            case "helpers": agents.preview(.helpers)
            case "question": agents.preview(.question)
            case "card", "compact":
                agents.model.previewDisplay = word == "card" ? .card : .compact
                agents.preview(agents.model.preview)
            default: agents.preview(AgentPose(rawValue: word).map(AgentPreview.pose))
            }
        case "agents": settings.preferences.agents.isOn = word != "off"
        // away 300: nobody has touched the Mac for five minutes. away 0 is a touch, away off believes the Mac again
        case "away": agents.pretend(absence: number)
        // battery 29 plugged charging minutes=80
        case "battery":
            battery.receive(BatteryReading(
                level: Int(number ?? 50), isPluggedIn: words.contains("plugged"), isCharging: words.contains("charging"),
                isCharged: words.contains("charged"), isLowPower: words.contains("lowpower"), minutes: Self.value("minutes", in: words)
            ))
        // event Name_with_spaces 12 30 link: starts at a full minute 12 minutes from now, takes 30. event clear
        case "event": changeEvents(word, words)
        // mode work Deep_work, mode sleep, mode off
        case "mode":
            let name = words.dropFirst(2).first?.replacingOccurrences(of: "_", with: " ")
            focus.receive(FocusMode(filter: FocusMode.Kind(rawValue: word), name: name))
        // device on Name airPodsPro, device charge Name left=80 right=70 box=20 charging=right, device off Name
        case "device": changeDevice(word, words.dropFirst(2).first ?? "", words)
        // The same as a click on the first session of the card
        case "focus": agents.model.sessions.first.map(agents.model.focus)
        // Puts the panel of the lock screen above the desktop for so many seconds
        case "rehearse": lockScreen.rehearse(seconds: number ?? 2)
        // tap window 300 420, tap sheet 40 20, tap popover 80 200
        case "tap":
            let numbers = words.dropFirst(2).compactMap(Double.init)
            if numbers.count == 2 { DebugMouse.click(word, at: CGPoint(x: numbers[0], y: numbers[1])) }
        // introduction 2 opens the third page, introduction down swipes there, introduction end leaves the way the last button does
        case "introduction" where word == "end": introduction.finish()
        case "introduction" where SwipeDirection(rawValue: word) != nil: SwipeDirection(rawValue: word).map(introduction.swipe)
        case "introduction": introduction.reveal(Introduction.Page(rawValue: Int(word) ?? 0) ?? .hello)
        // demos lowBattery limit, or demos 3 for the fourth nine of them
        case "demos":
            let page = Int(word).map { Array(Demo.allCases.dropFirst($0 * 9).prefix(9)) }
            let demos = page ?? words.dropFirst().compactMap(Demo.init(rawValue:))
            DebugDemos.show(demos, columns: min(demos.count, 3), settings: settings, agents: agents.model)
        // update 1.2.0 makes one up, update none gets no answer, update alone asks GitHub
        case "update":
            if word.isEmpty { Task { await updates.check() } } else { updates.pretend(newest: AppVersion(word)) }
        case "ask": center.send(.attentionRequested)
        case "answer": center.send(.attentionResolved)
        default: Log.app.error("Unknown debug command: \(name, privacy: .public)")
        }
    }

    private static func value(_ name: String, in words: [String]) -> Int? {
        words.first { $0.hasPrefix(name + "=") }.flatMap { Int($0.dropFirst(name.count + 1)) }
    }

    private func changeEvents(_ name: String, _ words: [String]) {
        guard name != "clear" else { return calendar.made = [] }
        let numbers = words.dropFirst(2).compactMap(Double.init)
        let start = ((Date.now.timeIntervalSince1970 / 60).rounded(.up) + (numbers.first ?? 10)) * 60
        calendar.made = (calendar.made ?? []) + [CalendarEvent(
            id: name, title: name.replacingOccurrences(of: "_", with: " "), start: start, end: start + (numbers.dropFirst().first ?? 30) * 60,
            calendar: "made", tint: CalendarEvent.Tint(red: 0.9, green: 0.4, blue: 0.2),
            link: words.contains("link") ? URL(string: "https://meet.google.com/abc-defg-hij") : nil
        )]
    }

    private func changeDevice(_ change: String, _ word: String, _ words: [String]) {
        devices.ignoreRealDevices()
        let name = word.replacingOccurrences(of: "_", with: " ")
        switch change {
        case "on": gadgets[name] = DeviceSighting(address: nil, name: name, kind: words.last.flatMap(Device.Kind.init(rawValue:)))
        case "charge":
            gadgets[name]?.charge = DeviceCharge(
                whole: Self.value("whole", in: words), left: Self.value("left", in: words), right: Self.value("right", in: words),
                box: Self.value("box", in: words),
                charging: Set(DeviceCharge.Part.allCases.filter { words.contains("charging") || words.contains("charging=\($0)") })
            )
            return devices.receive(Array(gadgets.values), from: .power)
        default: gadgets[name] = nil
        }
        devices.receive(gadgets.values.map { DeviceSighting(address: nil, name: $0.name, kind: $0.kind) }, from: .sound)
    }

    /// Presses the buttons of the Agent Sessions page, but only for a made-up folder of Claude Code.
    private func changeHooks(_ word: String) {
        guard UserDefaults.standard.string(forKey: "claudeFolder") != nil else { return Log.app.error("Start with -claudeFolder first") }
        switch word {
        case "prepare": agents.connection.prepare()
        case "connect": agents.connection.connect()
        case "disconnect": agents.connection.disconnect()
        default: agents.connection.cancel()
        }
    }
}
#endif
