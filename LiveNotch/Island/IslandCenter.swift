import AppKit
import LiveNotchCore
import Observation

/// Keeps one island on every screen that should have one and tells all of them what happens.
@MainActor
@Observable
final class IslandCenter {
    private(set) var islands: [IslandController] = []
    /// Whether somebody in front of the Mac could see an island now.
    @ObservationIgnored private(set) var isInSight = true {
        didSet { if isInSight != oldValue { sightChanged(isInSight) } }
    }
    @ObservationIgnored var sightChanged: @MainActor (Bool) -> Void = { _ in }
    /// Where the player can go from here. A swipe that leads nowhere should not move the island.
    @ObservationIgnored var skips: Set<IslandEffect.Skip> = [] {
        didSet { if skips != oldValue { arrange() } }
    }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let music: MusicModel
    @ObservationIgnored private let agents: AgentModel
    @ObservationIgnored private let calendar: CalendarModel
    @ObservationIgnored private let notices: NoticeModel
    @ObservationIgnored private let menu: AppMenu
    @ObservationIgnored private let openSettings: @MainActor () -> Void
    @ObservationIgnored private let spaces = SpaceProbe()
    @ObservationIgnored private let space = IslandSpace()

    @ObservationIgnored private var missionControl: MissionControlWatcher?
    @ObservationIgnored private var videos: VideoWatcher?
    @ObservationIgnored private var sight: SightWatcher?
    @ObservationIgnored private var screens: ScreenWatcher?
    @ObservationIgnored private var update: ObservedUpdate<Wanted>?
    @ObservationIgnored private var pointerScreen: EventMonitor?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var placed: [Place] = []
    /// What the next island begins with. While there is none, for example between the display that has gone
    /// and the one that takes its place, this one hears what happens instead.
    @ObservationIgnored private var memory = IslandState()

    /// A window with other values here has to be made again.
    private struct Place: Equatable {
        var display: CGDirectDisplayID
        /// Only without a Space of our own. In it the island hides by itself.
        var isTransient: Bool
    }

    private struct Wanted {
        var preferences: Preferences
        var isPaused: Bool
    }

    init(
        settings: AppSettings, music: MusicModel, agents: AgentModel, calendar: CalendarModel, notices: NoticeModel, menu: AppMenu,
        openSettings: @escaping @MainActor () -> Void
    ) {
        self.settings = settings
        self.music = music
        self.agents = agents
        self.calendar = calendar
        self.notices = notices
        self.menu = menu
        self.openSettings = openSettings
    }

    func start() {
        screens = ScreenWatcher(
            vanished: { [unowned self] in removeVanished() },
            changed: { [unowned self] in arrange() }
        )
        pointerScreen = EventMonitor(.mouseMoved) { [unowned self] _ in followPointer() }
        let workspace = NSWorkspace.shared.notificationCenter
        listen(workspace, NSWorkspace.activeSpaceDidChangeNotification) { [unowned self] in
            conceal()
            videos?.follow(placed.map(\.display))
        }
        listen(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification) { [unowned self] in arrange() }
        space?.passingChanged = { [unowned self] in conceal() }
        sight = SightWatcher { [unowned self] sight in
            if sight.isClear { space?.renew() }
            look()
        }
        update = ObservedUpdate { [settings] in
            Wanted(preferences: settings.preferences, isPaused: settings.isPaused)
        } apply: { [unowned self] wanted in
            arrange(wanted)
        }
    }

    func send(_ event: IslandEvent) {
        if islands.isEmpty { _ = memory.handle(event, rules: settings.preferences.rules) }
        for island in islands { island.model.send(event) }
    }

    /// Shows what a movement from the Motion page looks like on the real notch.
    func play(_ kind: MotionKind) {
        let full = HUD(kind: .volume, level: 1)
        switch kind {
        case .hover: send(.preview(.hover))
        case .open: send(.preview(.open))
        case .hud: send(.overlay(.hud(HUD(kind: .volume, level: 0.6)), seconds: 1.4))
        case .edge:
            send(.overlay(.hud(full), seconds: 1.8))
            Task {
                for press in 0..<3 {
                    try? await IslandClock.shared.wait(press == 0 ? 0.5 : 0.16)
                    send(.overlay(.hud(HUD(kind: .volume, level: 1, limit: .upper)), seconds: 1.2))
                }
            }
        }
    }

    private func arrange() {
        arrange(Wanted(preferences: settings.preferences, isPaused: settings.isPaused))
    }

    private func arrange(_ wanted: Wanted) {
        let preferences = wanted.preferences
        let chosen = NSScreen.chosen(by: preferences.display)
        let places = chosen.map { Place(display: $0.displayID, isTransient: space == nil && preferences.hideInMissionControl) }
        var rules = preferences.rules
        rules.skips = skips
        let style = IslandStyle(
            motion: Motion(preferences.motion, reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion),
            rules: rules,
            maximumWing: preferences.maximumWing,
            hasOutline: preferences.contrastOutline,
            hasHaptics: preferences.hapticFeedback,
            hasNaturalSwipes: preferences.naturalSwipes,
            hidesFromCapture: preferences.hideFromScreenCapture,
            indicators: Dictionary(uniqueKeysWithValues: HUD.Kind.allCases.map { ($0, preferences.indicator($0).look) })
        )

        watchMissionControl(space != nil && preferences.hideInMissionControl)
        watchVideos(preferences.hideInVideo && !preferences.hideInFullscreen)
        remember()
        var old = Array(zip(placed, islands))
        islands = zip(chosen, places).map { screen, place in
            let geometry = NotchGeometry(
                screen: screen.metrics, tuning: preferences.tuning, forceDrawnNotch: preferences.forceDrawnNotch
            )
            if let index = old.firstIndex(where: { $0.0 == place }) {
                let island = old.remove(at: index).1
                island.apply(style, geometry: geometry)
                return island
            }
            // Starts hidden when it has to be, instead of showing up for a moment first
            var state = IslandState(after: memory)
            _ = state.handle(.paused(wanted.isPaused), rules: style.rules)
            _ = state.handle(concealment(on: place.display), rules: style.rules)
            _ = state.handle(.video(isVideo(on: place.display)), rules: style.rules)
            return IslandController(
                state: state, geometry: geometry, style: style, space: space, isTransient: place.isTransient,
                localizer: settings.localizer, music: music, agents: agents, calendar: calendar, notices: notices, menu: menu,
                openSettings: openSettings
            )
        }
        placed = places
        for (_, island) in old { island.close() }
        pointerScreen?.run(preferences.display == .pointer)
        for island in islands where island.model.state.isPaused != wanted.isPaused {
            island.model.send(.paused(wanted.isPaused))
        }
        conceal()
        videos?.follow(placed.map(\.display))
    }

    private func remember() {
        if let island = islands.first { memory = island.model.state }
    }

    private func removeVanished() {
        remember()
        let present = Set(NSScreen.screens.map(\.displayID))
        for (place, island) in zip(placed, islands) where !present.contains(place.display) { island.close() }
        let kept = zip(placed, islands).filter { present.contains($0.0.display) }
        placed = kept.map(\.0)
        islands = kept.map(\.1)
    }

    private func watchMissionControl(_ isOn: Bool) {
        space?.hidesInMissionControl = isOn
        if isOn != (missionControl != nil) {
            missionControl?.stop()
            missionControl = isOn ? MissionControlWatcher { [unowned self] in conceal() } : nil
        }
        missionControl?.place()
    }

    private func watchVideos(_ isOn: Bool) {
        guard isOn != (videos != nil) else { return }
        videos?.stop()
        videos = isOn ? spaces.map { VideoWatcher(spaces: $0) { [unowned self] in conceal() } } : nil
    }

    private func conceal() {
        // While Mission Control opens over a fullscreen window, macOS does not show anything new that is drawn
        // in the other windows. The island could only leave in one leap after that, so its window fades away.
        let isFrozen = space?.isOutranked == true || (missionControl?.isOpen == true && space?.isPassed == true)
        for (place, island) in zip(placed, islands) {
            island.model.send(concealment(on: place.display))
            island.model.send(.video(isVideo(on: place.display)))
            island.fade(isFrozen)
        }
        look()
    }

    private func look() {
        let isCovered = islands.allSatisfy { $0.model.state.isConcealed || $0.model.state.isPaused }
        isInSight = !isCovered && sight?.sight.isClear != false
    }

    private func concealment(on display: CGDirectDisplayID) -> IslandEvent {
        let isFullscreen = settings.preferences.hideInFullscreen && spaces.map { $0.isFullscreen($0.current(on: display)) } == true
        return .concealed(isFullscreen || missionControl?.isOpen == true, briefly: !isFullscreen)
    }

    private func isVideo(on display: CGDirectDisplayID) -> Bool { videos?.isVideo(on: display) == true }

    private func followPointer() {
        guard let screen = NSScreen.chosen(by: .pointer).first, screen.displayID != placed.first?.display else { return }
        arrange()
    }

    private func listen(_ center: NotificationCenter, _ name: Notification.Name, _ handle: @escaping @MainActor () -> Void) {
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { handle() }
        })
    }

    #if DEBUG
    /// Makes every island anew, the way another screen does.
    func renew() {
        remember()
        for island in islands { island.close() }
        islands = []
        placed = []
        arrange()
    }

    /// What happens after an unlock.
    func renewSpace() { space?.renew() }
    #endif
}
