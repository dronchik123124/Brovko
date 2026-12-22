import Testing
@testable import BrovkoCore

struct AttentionStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func permissionRequestPulsesThenStaysCalm() {
        send(.activityStarted(.agentSessions))
        #expect(send(.attentionRequested).contains(.startTimer(.calmDown, rules.attentionPulse)))
        #expect(state.attention == .calling)
        send(.timerFired(.calmDown))
        #expect(state.attention == .waiting)
        #expect(state.phase == .compact)
        send(.attentionResolved)
        #expect(state.attention == .none)
    }

    @Test mutating func hudIsShownOverAPendingPermission() {
        send(.activityStarted(.agentSessions), .attentionRequested, .overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hud)
        #expect(state.attention == .calling)
        send(.timerFired(.calmDown), .timerFired(.overlay))
        #expect(state.phase == .compact)
        #expect(state.attention == .waiting)
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test mutating func permissionComesForwardInTheClosedIslandButNotInAnOpenCard() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .pointerEntered, .clicked)
        send(.attentionRequested)
        #expect(state.phase == .expanded)
        #expect(state.cardActivity == .nowPlaying)
        send(.swiped(.up))
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test mutating func permissionBringsBackATuckedActivity() {
        send(.activityStarted(.agentSessions), .swiped(.up))
        #expect(state.phase == .hidden)
        send(.attentionRequested)
        #expect(state.phase == .compact)
    }

    @Test mutating func endedSessionTakesItsRequestWithIt() {
        send(.activityStarted(.agentSessions), .attentionRequested)
        #expect(send(.activityEnded(.agentSessions)).contains(.cancelTimer(.calmDown)))
        #expect(state.attention == .none)
        #expect(state.phase == .hidden)
    }
}
