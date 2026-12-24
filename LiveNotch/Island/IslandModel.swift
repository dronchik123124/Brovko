import LiveNotchCore
import Observation

/// Runs the state machine for one island: feeds it events, keeps its timers and passes its wishes on.
@MainActor
@Observable
final class IslandModel {
    private(set) var state: IslandState

    @ObservationIgnored var rules = IslandRules()
    @ObservationIgnored var stateChanged: ((_ old: IslandState, _ new: IslandState) -> Void)?
    @ObservationIgnored var perform: ((IslandEffect) -> Void)?
    @ObservationIgnored private var timers: [IslandTimer: Task<Void, Never>] = [:]

    init(state: IslandState = IslandState()) {
        self.state = state
    }

    func send(_ event: IslandEvent) {
        let old = state
        let effects = state.handle(event, rules: rules)
        if old != state { stateChanged?(old, state) }
        for effect in effects {
            switch effect {
            case .startTimer(let timer, let seconds): start(timer, seconds: seconds)
            case .cancelTimer(let timer): timers.removeValue(forKey: timer)?.cancel()
            default: perform?(effect)
            }
        }
    }

    func stop() {
        for timer in timers.values { timer.cancel() }
        timers = [:]
    }

    /// Back to an empty island, whatever it was busy with.
    func reset() {
        stop()
        let old = state
        state = IslandState()
        if old != state { stateChanged?(old, state) }
    }

    private func start(_ timer: IslandTimer, seconds: Double) {
        timers[timer]?.cancel()
        timers[timer] = Task { [weak self] in
            guard (try? await IslandClock.shared.wait(seconds)) != nil, !Task.isCancelled else { return }
            self?.timers[timer] = nil
            self?.send(.timerFired(timer))
        }
    }
}
