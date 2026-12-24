import Testing
@testable import LiveNotchCore

struct AttentionStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func previewDoesNotReplaceTheRealActivityOrLeaveNewsBehind() {
        send(.activityStarted(.nowPlaying), .agentPreview(.compact), .attentionRequested, .overlay(.peek(.agentSessions), seconds: 3))
        #expect(state.attention == .calling)
        #expect(state.compactActivity == .agentSessions)
        #expect(state.activities == [.nowPlaying])
        send(.clicked)
        #expect(state.cardPage == .activity(.agentSessions))
        send(.clickedOutside, .overlay(.peek(.agentSessions), seconds: 3), .agentPreview(nil))
        #expect(state.attention == .none)
        #expect(state.overlay == nil)
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func previewCanReplayInTheOpenCardAndReturnToCompact() {
        send(.agentPreview(.card), .clickedOutside, .agentPreview(.card))
        #expect(state.cardPage == .activity(.agentSessions))
        #expect(!state.holdsKeyboard)
        send(.agentPreview(.compact))
        #expect(state.phase == .compact)
        send(.agentPreview(.card), .agentPreview(nil))
        #expect(state.phase == .hidden)
        #expect(!state.isPreview)
    }

    @Test mutating func previewKeepsTheExistingOrderAndDoesNotDuplicateSessions() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .agentPreview(.compact))
        #expect(state.cardPages(rules).filter { $0 == .activity(.agentSessions) }.count == 1)
        #expect(state.visibleActivity == .agentSessions)
        send(.agentPreview(nil))
        #expect(state.visibleActivity == .nowPlaying)
        #expect(state.activities == [.nowPlaying, .agentSessions])
    }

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
        #expect(state.cardPage == .activity(.nowPlaying))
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

    @Test mutating func theIslandPulsesOnlyWhileItCalls() {
        send(.activityStarted(.agentSessions))
        #expect(send(.attentionRequested).contains(.pulse))
        #expect(send(.timerFired(.pulse)) == [.pulse, .startTimer(.pulse, rules.pulsePause)])
        send(.pointerEntered, .clicked)
        #expect(send(.timerFired(.pulse)) == [.startTimer(.pulse, rules.pulsePause)])
        send(.clickedOutside, .timerFired(.calmDown))
        #expect(send(.timerFired(.pulse)) == [])
    }

    @Test mutating func theNextSongDoesNotTalkOverARequest() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .attentionRequested, .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(state.phase == .compact)
        send(.overlay(.peek(.agentSessions), seconds: 3))
        #expect(state.phase == .peek)
        #expect(state.compactActivity == .agentSessions)
        // Nor when it had to wait for the volume
        send(.timerFired(.overlay), .attentionResolved, .overlay(Self.volume, seconds: 1), .overlay(.peek(.nowPlaying), seconds: 2), .attentionRequested)
        send(.timerFired(.overlay))
        #expect(state.phase == .compact)
    }

    @Test mutating func newsBringTheirOwnPictureForAMoment() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .overlay(.peek(.agentSessions), seconds: 3))
        #expect(state.visibleActivity == .nowPlaying)
        #expect(state.compactActivity == .agentSessions)
        send(.timerFired(.overlay))
        #expect(state.compactActivity == .nowPlaying)
    }

    @Test mutating func anotherScreenShowsTheRequestWithoutCallingAgain() {
        send(.activityStarted(.agentSessions), .attentionRequested)
        #expect(IslandState(after: state).attention == .waiting)
    }

    /// The old screen is gone and the next one is not there yet. Nobody runs the timers meanwhile.
    @Test mutating func anAnswerBetweenTwoScreensCounts() {
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions), .attentionRequested, .clicked)
        var next = IslandState(after: state)
        #expect(next.visibleActivity == .agentSessions)
        send(.attentionResolved, .activityEnded(.nowPlaying))
        next = IslandState(after: state)
        #expect(next.attention == .none)
        #expect(next.activities == [.agentSessions])
        send(.attentionRequested, .activityEnded(.agentSessions))
        #expect(IslandState(after: state) == IslandState(after: IslandState(after: state)))
        #expect(IslandState(after: state).phase == .hidden)
    }
}
