@testable import LiveNotchCore

/// Lets a test read like a story: what happened, then what the island looks like.
protocol IslandStateSuite {
    var state: IslandState { get set }
    var rules: IslandRules { get set }
}

extension IslandStateSuite {
    static var volume: Overlay { .hud(HUD(kind: .volume, level: 0.5)) }

    @discardableResult
    mutating func send(_ events: IslandEvent...) -> [IslandEffect] {
        events.flatMap { state.handle($0, rules: rules) }
    }
}

extension IslandEffect {
    func isTimer(_ timer: IslandTimer) -> Bool {
        if case .startTimer(timer, _) = self { true } else { false }
    }
}
