import Testing
@testable import BrovkoCore

struct RandomStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func randomEventsNeverLeaveTheIslandStuck() {
        var random = SeededRandom(seed: 21)
        let events: [IslandEvent] = [
            .pointerEntered, .pointerExited, .pointerIsFar, .clicked, .clickedOutside, .escapePressed,
            .swiped(.up), .swiped(.down), .swiped(.left), .swiped(.right),
            .activityStarted(.nowPlaying), .activityChanged(.nowPlaying), .activityEnded(.nowPlaying),
            .activityStarted(.agentSessions), .activityEnded(.agentSessions), .attentionRequested, .attentionResolved,
            .overlay(Self.volume, seconds: 1.5), .overlay(.peek, seconds: 2), .overlay(.alert(.focus), seconds: 5),
            .preview(.open), .preview(.hover), .concealed(true), .concealed(false), .paused(true), .paused(false),
        ]
        for _ in 0..<400 {
            var running: Set<IslandTimer> = []
            state = IslandState()
            for _ in 0..<60 {
                var event = events.randomElement(using: &random)!
                if let due = first(of: running), Bool.random(using: &random) {
                    running.remove(due)
                    event = .timerFired(due)
                }
                track(send(event), in: &running)
                #expect(state.holdsKeyboard ? state.phase == .expanded : true)
                #expect(state.overlay == nil || running.contains(.overlay))
                #expect(state.attention != .calling || running.contains(.calmDown))
                #expect(state.attention == .none || state.activities.contains(.agentSessions))
            }
            track(send(.paused(false), .concealed(false), .activityEnded(.nowPlaying), .activityEnded(.agentSessions), .pointerIsFar), in: &running)
            for _ in 0..<10 {
                guard let next = first(of: running) else { break }
                running.remove(next)
                track(send(.timerFired(next)), in: &running)
            }
            #expect(state.phase == .hidden)
            #expect(running.isEmpty)
        }
    }

    /// A set has no stable order, and a failing run has to be repeatable.
    private func first(of running: Set<IslandTimer>) -> IslandTimer? {
        running.min { $0.rawValue < $1.rawValue }
    }

    private func track(_ effects: [IslandEffect], in running: inout Set<IslandTimer>) {
        for effect in effects {
            switch effect {
            case .startTimer(let timer, _): running.insert(timer)
            case .cancelTimer(let timer): running.remove(timer)
            default: break
            }
        }
    }
}
