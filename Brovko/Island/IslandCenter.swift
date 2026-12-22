import AppKit
import BrovkoCore
import Observation

/// Keeps one island on every screen that should have one and tells all of them what happens.
@MainActor
@Observable
final class IslandCenter {
    private(set) var islands: [IslandController] = []

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let menu: AppMenu
    @ObservationIgnored private let openSettings: @MainActor () -> Void
    @ObservationIgnored private let spaces = SpaceProbe()

    @ObservationIgnored private var screens: ScreenWatcher?
    @ObservationIgnored private var update: ObservedUpdate<Wanted>?
    @ObservationIgnored private var pointerScreen: EventMonitor?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var placed: [Place] = []

    /// A window with other values here has to be made again.
    private struct Place: Equatable {
        var display: CGDirectDisplayID
        var hidesInMissionControl: Bool
    }

    private struct Wanted {
        var preferences: Preferences
        var isPaused: Bool
    }

    init(settings: AppSettings, menu: AppMenu, openSettings: @escaping @MainActor () -> Void) {
        self.settings = settings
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
        listen(workspace, NSWorkspace.activeSpaceDidChangeNotification) { [unowned self] in noticeFullscreen() }
        listen(workspace, NSWorkspace.accessibilityDisplayOptionsDidChangeNotification) { [unowned self] in arrange() }
        update = ObservedUpdate { [settings] in
            Wanted(preferences: settings.preferences, isPaused: settings.isPaused)
        } apply: { [unowned self] wanted in
            arrange(wanted)
        }
    }

    func send(_ event: IslandEvent) {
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
        let places = chosen.map { Place(display: $0.displayID, hidesInMissionControl: preferences.hideInMissionControl) }
        let style = IslandStyle(
            motion: Motion(preferences.motion, reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion),
            rules: preferences.rules,
            maximumWing: preferences.maximumWing,
            hasOutline: preferences.contrastOutline,
            hasHaptics: preferences.hapticFeedback,
            hasNaturalSwipes: preferences.naturalSwipes,
            hidesFromCapture: preferences.hideFromScreenCapture,
            indicators: Dictionary(uniqueKeysWithValues: HUD.Kind.allCases.map { ($0, preferences.indicator($0).look) })
        )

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
            var state = IslandState()
            _ = state.handle(.paused(wanted.isPaused), rules: style.rules)
            _ = state.handle(.concealed(isConcealed(on: place.display)), rules: style.rules)
            return IslandController(
                state: state, geometry: geometry, style: style, hidesInMissionControl: place.hidesInMissionControl,
                localizer: settings.localizer, menu: menu, openSettings: openSettings
            )
        }
        placed = places
        for (_, island) in old { island.close() }
        pointerScreen?.run(preferences.display == .pointer)
        for island in islands where island.model.state.isPaused != wanted.isPaused {
            island.model.send(.paused(wanted.isPaused))
        }
        noticeFullscreen()
    }

    private func removeVanished() {
        let present = Set(NSScreen.screens.map(\.displayID))
        for (place, island) in zip(placed, islands) where !present.contains(place.display) { island.close() }
        let kept = zip(placed, islands).filter { present.contains($0.0.display) }
        placed = kept.map(\.0)
        islands = kept.map(\.1)
    }

    private func noticeFullscreen() {
        for (place, island) in zip(placed, islands) {
            let isConcealed = isConcealed(on: place.display)
            if island.model.state.isConcealed != isConcealed { island.model.send(.concealed(isConcealed)) }
        }
    }

    private func isConcealed(on display: CGDirectDisplayID) -> Bool {
        settings.preferences.hideInFullscreen && spaces?.isFullscreen(display: display) == true
    }

    private func followPointer() {
        guard let screen = NSScreen.chosen(by: .pointer).first, screen.displayID != placed.first?.display else { return }
        arrange()
    }

    private func listen(_ center: NotificationCenter, _ name: Notification.Name, _ handle: @escaping @MainActor () -> Void) {
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { handle() }
        })
    }
}
