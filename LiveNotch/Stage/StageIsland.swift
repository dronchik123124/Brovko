import AppKit
import LiveNotchCore

/// The real island with made-up news, for the explanations in the settings and for the introduction. It has the same
/// states, springs and views as the one on the notch, only no window, no sources and nothing to save.
@MainActor
final class StageIsland {
    let view: IslandView
    let settings: AppSettings
    /// What the island wants from the rest of the app: a tap of the trackpad, the next track.
    var asked: (IslandEffect) -> Void = { _ in }

    private let model = IslandModel()
    private let content = IslandContent()
    private let music = MusicModel()
    private let agents = AgentModel()
    private let calendar: CalendarModel
    private let notices: NoticeModel
    private let hasNotch: Bool
    private let reduceMotion: Bool
    private var presentation: IslandPresentation
    private var driver: FrameDriver?
    private var swipes = SwipeRecognizer()
    private var song = 0

    private static let notched = ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        topInset: 32,
        leftOfNotch: CGRect(x: 0, y: 950, width: 663.5, height: 32),
        rightOfNotch: CGRect(x: 848.5, y: 950, width: 663.5, height: 32)
    )
    private static let plain = ScreenMetrics(frame: CGRect(x: 0, y: 0, width: 1512, height: 982))

    init(like real: AppSettings, characters: [SpriteSheet], rules: IslandRules = IslandRules(), hasNotch: Bool = true, reduceMotion: Bool = false) {
        settings = AppSettings(onStage: real)
        calendar = CalendarModel(settings: settings)
        notices = NoticeModel(settings: settings)
        self.hasNotch = hasNotch
        self.reduceMotion = reduceMotion
        presentation = IslandPresentation(layout: IslandLayout(state: IslandState(), geometry: Self.geometry(settings, hasNotch: hasNotch)))
        view = IslandView(content: content, music: music, agents: agents, calendar: calendar, notices: notices, localizer: settings.localizer)
        agents.characters = characters
        music.canChooseOutput = false
        model.rules = rules
        model.stateChanged = { [weak self] old, new in self?.follow(old, new) }
        model.perform = { [weak self] effect in self?.perform(effect) }
        view.clicked = { [weak self] in self?.send(.clicked) }
        content.clicked = { [weak self] in self?.send(.clicked) }
        content.turn = { [weak self] page in self?.send(.pagePicked(page)) }
        content.close = { [weak self] in self?.send(.clickedOutside) }
        music.perform = { [weak self] order in self?.obey(order) }
        driver = FrameDriver(view: view) { [weak self] time in self?.step(by: time) ?? false }
        // The card may open on them before they are news
        play(StageSong.all[0], isPlaying: false)
        invite(.soon)
        readSettings()
        settle()
    }

    var state: IslandState { model.state }

    /// Changes the settings of the stage. The person's own stay as they are.
    func change(_ edit: (inout Preferences) -> Void) {
        let old = Self.geometry(settings, hasNotch: hasNotch)
        edit(&settings.preferences)
        readSettings()
        if Self.geometry(settings, hasNotch: hasNotch) != old {
            let next = layout(for: model.state)
            content.show(model.state, in: next, rules: model.rules)
            move(to: next, as: .hoverOut)
        }
        draw()
    }

    /// Learns what the news are about. The island hears of them later, from the cues.
    func prepare(_ action: DemoAction) {
        switch action {
        case .music(let action): follow(action)
        case .battery(let news, let level):
            let isPluggedIn = news == .pluggedIn || news == .charged
            let minutes: Int? = switch news {
            case .pluggedIn: 48
            case .unplugged: 340
            case .low: level * 4
            default: nil
            }
            notices.battery = NoticeModel.Battery(news: news, reading: BatteryReading(
                level: level, isPluggedIn: isPluggedIn, isCharging: news == .pluggedIn, isCharged: news == .charged, isLowPower: news == .lowPowerOn,
                minutes: minutes
            ))
        case .device(let kind, let moment):
            let device = Self.device(kind, isLow: moment == .low, localizer: settings.localizer)
            switch moment {
            case .connected: notices.tell(.connected(device))
            case .disconnected: notices.tell(.disconnected(device))
            case .low: notices.tell(.low(device))
            }
        case .focus(let kind, let isOn, _):
            let mode = FocusMode(kind: kind)
            notices.focusNews = FocusNews(mode: mode, isOn: isOn)
            notices.focus = isOn ? mode : nil
        case .event(let moment, _): invite(moment)
        case .session(let session):
            let sessions = session.sessions(at: Date.now.timeIntervalSince1970)
            agents.follow(sessions)
            agents.news = sessions.first
        default: break
        }
    }

    func send(_ event: IslandEvent) { model.send(event) }

    func reset() { model.reset() }

    /// The pointer of the person, counted from the middle of the top edge.
    func follow(pointer: CGPoint) {
        let region = PointerRegion(drawn: presentation.frame.contour, layout: presentation.layout)
        let wasInside = model.state.isPointerInside
        let isInside = region.contains(pointer, wasInside: wasInside)
        if isInside != wasInside { model.send(isInside ? .pointerEntered : .pointerExited) }
    }

    /// The fingers of the person, the way the real island reads them.
    /// - Returns: the swipe once it counts.
    func follow(_ sample: SwipeRecognizer.Sample) -> SwipeDirection? {
        let state = model.state
        let rules = model.rules
        var done: SwipeDirection?
        switch swipes.handle(sample, accepts: { state.responds(to: $0, rules: rules) }) {
        case .ignored: return nil
        case .dragging(let direction, let distance): presentation.pull(direction, by: distance)
        case .released: presentation.release()
        case .swiped(let direction):
            model.send(.swiped(direction))
            presentation.release()
            done = direction
        }
        driver?.start()
        return done
    }

    /// The shape follows the fingers before the swipe counts.
    func pull(_ direction: SwipeDirection, by distance: Double) {
        presentation.pull(direction, by: distance)
        driver?.start()
    }

    func release() {
        presentation.release()
        driver?.start()
    }

    /// Everything is where it was going, without the way there.
    func settle() {
        presentation.finish()
        _ = step(by: 0)
    }

    func stop() {
        model.stop()
        driver?.stop()
    }

    private static func geometry(_ settings: AppSettings, hasNotch: Bool) -> NotchGeometry {
        NotchGeometry(screen: hasNotch ? notched : plain, forceDrawnNotch: settings.preferences.forceDrawnNotch)
    }

    private func layout(for state: IslandState) -> IslandLayout {
        IslandLayout(state: state, geometry: Self.geometry(settings, hasNotch: hasNotch), maximumWing: settings.preferences.maximumWing)
    }

    private func readSettings() {
        let preferences = settings.preferences
        content.looks = Dictionary(uniqueKeysWithValues: HUD.Kind.allCases.map { ($0, preferences.indicator($0).look) })
        music.settings = preferences.music
        agents.settings = preferences.agents
    }

    private func follow(_ old: IslandState, _ new: IslandState) {
        let next = layout(for: new)
        content.show(new, in: next, rules: model.rules)
        presentation.setLevel(of: new.overlay)
        if next != presentation.layout {
            move(to: next, as: Motion.Move(from: old, to: new))
        } else {
            driver?.start()
        }
    }

    private func move(to layout: IslandLayout, as move: Motion.Move) {
        view.place(layout)
        presentation.move(to: layout, as: move, motion: Motion(settings.preferences.motion, reduceMotion: reduceMotion))
        driver?.start()
    }

    private func perform(_ effect: IslandEffect) {
        switch effect {
        case .push(let limit): presentation.push(limit)
        case .pulse: presentation.pulse()
        default: return asked(effect)
        }
        driver?.start()
    }

    private func draw() { view.draw(presentation.frame, hasOutline: settings.preferences.contrastOutline) }

    private func step(by time: Double) -> Bool {
        presentation.advance(by: time)
        content.follow(presentation.frame)
        draw()
        guard !presentation.isMoving else { return true }
        view.settle()
        content.forgetHidden(in: presentation.layout)
        return false
    }

    private static func device(_ kind: Device.Kind, isLow: Bool, localizer: Localizer) -> Device {
        let name: LocalizedStringResource = switch kind {
        case .keyboard: "Keyboard"
        case .mouse: "Mouse"
        default: "Headphones"
        }
        let charge = isLow ? DeviceCharge(whole: 10) : kind == .airPodsPro ? DeviceCharge(left: 82, right: 78) : DeviceCharge(whole: 86)
        return Device(id: "stage-\(kind.rawValue)", name: localizer(name), kind: kind, charge: charge)
    }

    private func invite(_ moment: CalendarNews.Moment) {
        let now = Date.now.timeIntervalSince1970
        let start = moment == .soon ? (now / 60).rounded(.up) * 60 + 9 * 60 : now - 1
        func event(_ title: LocalizedStringResource, at start: Double, _ tint: CalendarEvent.Tint) -> CalendarEvent {
            CalendarEvent(id: "stage-\(start)", title: settings.localizer(title), start: start, end: start + 1800, calendar: "", tint: tint)
        }
        let meeting = event("Meeting", at: start, CalendarEvent.Tint(red: 0.25, green: 0.56, blue: 0.96))
        let lunch = event("Lunch with a friend", at: start + 5400, CalendarEvent.Tint(red: 1, green: 0.62, blue: 0.24))
        var watcher = CalendarWatcher()
        _ = watcher.receive([meeting, lunch], at: now, settings: settings.preferences.calendar)
        calendar.follow(watcher)
        notices.event = CalendarNews(event: meeting, moment: moment)
    }

    private func follow(_ action: DemoAction.Music) {
        let count = StageSong.all.count
        switch action {
        case .play: play(StageSong.all[song], isPlaying: true)
        case .playVideo: play(StageSong.video, isPlaying: true)
        case .pause, .stop: change { $0.isPlaying = false }
        case .next, .previous:
            song = (song + (action == .next ? 1 : count - 1)) % count
            if settings.preferences.music.turnsCover { music.face.turns += 1 }
            play(StageSong.all[song], isPlaying: true)
        }
    }

    private func play(_ song: StageSong, isPlaying: Bool) {
        var now = NowPlaying(app: "", title: song.title)
        now.artist = song.artist
        now.duration = song.length
        now.position = PlayPosition(seconds: 47, time: Date.now.timeIntervalSince1970)
        now.isPlaying = isPlaying
        now.shuffle = music.now?.shuffle ?? .off
        now.repeats = music.now?.repeats ?? .off
        now.commands = [.togglePlayPause, .next, .previous, .seek, .changeShuffle, .changeRepeat]
        music.face.cover = song.cover
        music.follow(now)
    }

    private func change(_ edit: (inout NowPlaying) -> Void) {
        guard var now = music.now else { return }
        let time = Date.now.timeIntervalSince1970
        now.position = now.seconds(at: time).map { PlayPosition(seconds: $0, time: time) }
        edit(&now)
        music.follow(now)
    }

    /// The buttons of the card work on the stage too.
    private func obey(_ order: MediaOrder) {
        switch order {
        case .command(.togglePlayPause), .command(.play), .command(.pause): change { $0.isPlaying.toggle() }
        case .command(.next): asked(.skipTrack(.next))
        case .command(.previous): asked(.skipTrack(.previous))
        case .command: break
        case .seek(let seconds): change { $0.position = PlayPosition(seconds: seconds, time: Date.now.timeIntervalSince1970) }
        case .shuffle(let mode): change { $0.shuffle = mode }
        case .repeats(let mode): change { $0.repeats = mode }
        }
    }
}
