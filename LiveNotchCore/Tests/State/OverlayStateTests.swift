import Testing
@testable import LiveNotchCore

struct OverlayStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func hudShowsForItsTimeAndEveryChangeRestartsIt() {
        #expect(send(.overlay(Self.volume, seconds: 1.5)).contains(.startTimer(.overlay, 1.5)))
        #expect(state.phase == .hud)
        #expect(send(.overlay(Self.volume, seconds: 1.5)).contains(.startTimer(.overlay, 1.5)))
        send(.timerFired(.overlay))
        #expect(state.phase == .hidden)
    }

    @Test mutating func hudComesBackToTheActivityUnderIt() {
        send(.activityStarted(.nowPlaying), .overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hud)
        send(.timerFired(.overlay))
        #expect(state.phase == .compact)
    }

    @Test mutating func hudNeverClosesTheCard() {
        send(.pointerEntered, .clicked, .overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .expanded)
        #expect(state.overlay == Self.volume)
        send(.timerFired(.overlay))
        #expect(state.phase == .expanded)
        #expect(state.overlay == nil)
    }

    @Test mutating func hudPushesTheAlertAsideAndTheAlertReturns() {
        send(.overlay(.alert(.battery), seconds: 5), .overlay(Self.volume, seconds: 1.5))
        #expect(state.overlay == Self.volume)
        #expect(send(.timerFired(.overlay)).contains(.startTimer(.overlay, 5)))
        #expect(state.overlay == .alert(.battery))
    }

    @Test mutating func alertWaitsForTheHudAndBeatsThePeek() {
        send(.overlay(.peek(.nowPlaying), seconds: 2), .overlay(Self.volume, seconds: 1.5), .overlay(.alert(.device), seconds: 5), .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(state.overlay == Self.volume)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.device))
        send(.timerFired(.overlay))
        #expect(state.overlay == nil)
    }

    @Test mutating func aPermissionRequestGoesBeforeAnAlertAndTheAlertReturns() {
        let call = Overlay.peek(.agentSessions)
        send(.activityStarted(.agentSessions), .overlay(.alert(.battery), seconds: 5))
        // The news of a session that waits for nothing are not worth it
        send(.overlay(call, seconds: 3))
        #expect(state.overlay == .alert(.battery))
        send(.attentionRequested, .overlay(call, seconds: 3))
        #expect(state.overlay == call)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.battery))
    }

    @Test mutating func anAlertWaitsUntilAPermissionRequestIsRead() {
        let call = Overlay.peek(.agentSessions)
        send(.activityStarted(.agentSessions), .attentionRequested, .overlay(call, seconds: 3), .overlay(.alert(.device), seconds: 5))
        #expect(state.overlay == call)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.device))
        send(.timerFired(.overlay))
        send(.overlay(Self.volume, seconds: 1), .overlay(call, seconds: 3), .overlay(.alert(.device), seconds: 5), .timerFired(.overlay))
        #expect(state.overlay == call)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.device))
    }

    @Test mutating func aVolumeChangeKeepsBothTheRequestAndTheAlertBehindIt() {
        let call = Overlay.peek(.agentSessions)
        send(.activityStarted(.agentSessions), .attentionRequested, .overlay(call, seconds: 3), .overlay(.alert(.battery), seconds: 5))
        send(.overlay(Self.volume, seconds: 1.5), .overlay(Self.volume, seconds: 1.5))
        #expect(state.overlay == Self.volume)
        #expect(send(.timerFired(.overlay)).contains(.startTimer(.overlay, 3)))
        #expect(state.overlay == call)
        #expect(send(.timerFired(.overlay)).contains(.startTimer(.overlay, 5)))
        #expect(state.overlay == .alert(.battery))
        send(.timerFired(.overlay))
        #expect(state.overlay == nil)
    }

    @Test mutating func aRequestDuringAVolumeChangeKeepsTheAlertThatWaited() {
        let call = Overlay.peek(.agentSessions)
        send(.activityStarted(.agentSessions), .overlay(.alert(.battery), seconds: 5), .overlay(Self.volume, seconds: 1.5))
        send(.attentionRequested, .overlay(call, seconds: 3), .timerFired(.overlay))
        #expect(state.overlay == call)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.battery))
    }

    @Test mutating func anAnsweredRequestDoesNotHoldTheAlertUp() {
        send(.activityStarted(.agentSessions), .attentionRequested, .overlay(Self.volume, seconds: 1.5))
        send(.overlay(.peek(.agentSessions), seconds: 3), .overlay(.alert(.battery), seconds: 5), .attentionResolved, .timerFired(.overlay))
        #expect(state.overlay == .alert(.battery))
        send(.timerFired(.overlay))
        #expect(state.overlay == nil)
    }

    /// A click, a swipe, a pointer that rests, one that comes back, and the button on the Motion page.
    @Test(arguments: [
        [.clicked], [.swiped(.down)], [.pointerEntered, .timerFired(.openOnHover)], [.preview(.open)],
    ] as [[IslandEvent]])
    mutating func anAlertBehindTheNewsMovesUnderTheCardThatOpens(way: [IslandEvent]) {
        send(.activityStarted(.agentSessions), .attentionRequested, .overlay(.peek(.agentSessions), seconds: 3), .overlay(.alert(.battery), seconds: 5))
        var effects: [IslandEffect] = []
        for event in way { effects += send(event) }
        #expect(state.phase == .expanded)
        #expect(state.overlay == .alert(.battery))
        #expect(effects.last { $0.isTimer(.overlay) || $0 == .cancelTimer(.overlay) } == .startTimer(.overlay, 5))
        // And it does not come once more after the next volume change
        send(.timerFired(.overlay), .escapePressed, .overlay(Self.volume, seconds: 1.5), .timerFired(.overlay))
        #expect(state.overlay == nil)
    }

    @Test mutating func aCardThatOpensAgainTakesTheAlertToo() {
        send(.activityStarted(.agentSessions), .attentionRequested, .pointerEntered, .clicked, .pointerExited, .timerFired(.close))
        send(.overlay(.peek(.agentSessions), seconds: 3), .overlay(.alert(.battery), seconds: 5), .pointerEntered)
        #expect(state.phase == .expanded)
        #expect(state.overlay == .alert(.battery))
    }

    @Test mutating func anAlertDoesNotCloseTheCard() {
        send(.pointerEntered, .clicked, .overlay(.alert(.device), seconds: 3))
        #expect(state.phase == .expanded)
        #expect(state.overlay == .alert(.device))
        send(.timerFired(.overlay))
        #expect(state.phase == .expanded)
        #expect(state.overlay == nil)
    }

    @Test mutating func aNewTrackDuringAVolumeChangeIsAnnouncedAfterIt() {
        send(.activityStarted(.nowPlaying), .overlay(Self.volume, seconds: 1.5), .activityChanged(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(state.phase == .hud)
        #expect(send(.timerFired(.overlay)).contains(.startTimer(.overlay, 2)))
        #expect(state.phase == .peek)
        send(.timerFired(.overlay))
        #expect(state.phase == .compact)
    }

    @Test mutating func aVolumeChangeGoesOverThePeekAndLetsItComeBack() {
        send(.activityStarted(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2), .overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hud)
        send(.timerFired(.overlay))
        #expect(state.phase == .peek)
    }

    @Test mutating func aPeekLeavesTogetherWithItsMusic() {
        send(.activityStarted(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(send(.activityEnded(.nowPlaying)).contains(.cancelTimer(.overlay)))
        #expect(state.phase == .hidden)

        send(.activityStarted(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2), .overlay(Self.volume, seconds: 1.5), .activityEnded(.nowPlaying))
        #expect(state.phase == .hud)
        send(.timerFired(.overlay))
        #expect(state.phase == .hidden)
    }

    @Test mutating func peekIsPointlessOverAnOpenCard() {
        send(.activityStarted(.nowPlaying), .pointerEntered, .clicked, .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(state.overlay == nil)
    }

    @Test mutating func swipeUpDismissesTheOverlayBeforeTheActivity() {
        send(.activityStarted(.nowPlaying), .overlay(.alert(.battery), seconds: 5), .swiped(.up))
        #expect(state.phase == .compact)
    }

    @Test mutating func pressingAKeyAtTheLimitPushesTheIsland() {
        let full = HUD(kind: .volume, level: 1, limit: .upper)
        #expect(send(.overlay(.hud(full), seconds: 1.5)).contains(.push(.upper)))
        #expect(!send(.overlay(Self.volume, seconds: 1.5)).contains(.push(.upper)))
    }
}
