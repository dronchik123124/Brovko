import Testing
@testable import LiveNotchCore

struct RandomStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test(arguments: [false, true], IdleActivity.allCases)
    mutating func randomEventsNeverLeaveTheIslandStuck(expandOnHover: Bool, idle: IdleActivity) {
        rules.expandOnHover = expandOnHover
        rules.idle = idle
        var random = SeededRandom(seed: 21)
        let events: [IslandEvent] = [
            .pointerEntered, .pointerExited, .clicked, .clickedOutside, .escapePressed,
            .swiped(.up), .swiped(.down), .swiped(.left), .swiped(.right),
            .activityStarted(.nowPlaying), .activityChanged(.nowPlaying), .activityEnded(.nowPlaying),
            .contentChanged(.nowPlaying, isThere: true), .contentChanged(.nowPlaying, isThere: false),
            .contentChanged(.calendar, isThere: true), .contentChanged(.calendar, isThere: false),
            .contentChanged(.agentSessions, isThere: true), .contentChanged(.agentSessions, isThere: false),
            .pagePicked(.duo), .pagePicked(.activity(.nowPlaying)),
            .activityStarted(.agentSessions), .activityEnded(.agentSessions), .attentionRequested, .attentionResolved,
            .overlay(Self.volume, seconds: 1.5), .overlay(.peek(.nowPlaying), seconds: 2), .overlay(.alert(.focus), seconds: 5),
            .overlay(.peek(.agentSessions), seconds: 3),
            .preview(.open), .preview(.hover), .concealed(true), .concealed(true, briefly: true), .concealed(false), .paused(true), .paused(false),
            .video(true), .video(false),
        ]
        for _ in 0..<200 {
            var running: Set<IslandTimer> = []
            state = IslandState()
            for _ in 0..<60 {
                var event = events.randomElement(using: &random)!
                if let due = first(of: running), Bool.random(using: &random) {
                    running.remove(due)
                    event = .timerFired(due)
                }
                let before = state
                track(send(event), in: &running)
                // The card opens on what the closed island shows, and never on the clock instead
                if before.openness != .open, state.openness == .open, let seen = before.visibleActivity {
                    #expect(state.cardPage == .activity(seen))
                }
                #expect(state.holdsKeyboard ? state.phase == .expanded : true)
                #expect(state.overlay == nil || running.contains(.overlay))
                // Or it would come out of nowhere after the next volume change
                #expect(state.overlay != nil || state.keepsNews || (state.waitingPeek == nil && state.waitingAlert == nil))
                if state.isConcealed, let overlay = state.overlay { #expect(overlay.isHUD) }
                #expect(state.attention != .calling || running.contains(.calmDown))
                if let page = state.cardPage, page != .clock { #expect(state.cardPages(rules).contains(page)) }
                #expect(state.attention == .none || state.activities.contains(.agentSessions))
                if expandOnHover, state.isRaised, state.isPointerInside { #expect(running.contains(.openOnHover)) }
            }
            track(send(.paused(false), .concealed(false), .video(false), .activityEnded(.nowPlaying), .activityEnded(.agentSessions), .pointerExited), in: &running)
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
