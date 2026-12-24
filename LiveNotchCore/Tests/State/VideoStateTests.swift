import Testing
@testable import LiveNotchCore

struct VideoStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func aVideoPutsEverythingAwayUntilItIsOver() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .video(true))
        #expect(state.phase == .hidden)
        // The next video starts by itself
        send(.activityChanged(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(state.phase == .hidden)
        send(.video(false))
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func theNameOfTheVideoGoesAwayWithTheRest() {
        send(.activityStarted(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2))
        #expect(send(.video(true)).contains(.cancelTimer(.overlay)))
        #expect(state.phase == .hidden)
    }

    @Test mutating func aFinishedSessionComesOutAndHidesAgain() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .video(true))
        send(.activityChanged(.agentSessions), .overlay(.peek(.agentSessions), seconds: 3.5))
        #expect(state.phase == .peek)
        #expect(state.compactActivity == .agentSessions)
        send(.timerFired(.overlay))
        #expect(state.phase == .hidden)
    }

    @Test mutating func aRequestCallsAndThenHides() {
        send(.activityStarted(.agentSessions), .video(true), .attentionRequested, .overlay(.peek(.agentSessions), seconds: 3.5))
        #expect(state.phase == .peek)
        send(.timerFired(.overlay))
        #expect(state.phase == .compact)
        send(.timerFired(.calmDown))
        #expect(state.phase == .hidden)
        // It is still not answered
        send(.video(false))
        #expect(state.attention == .waiting)
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test(arguments: [Overlay.alert(.battery), volume])
    mutating func alertsAndTheVolumeComeOutToo(overlay: Overlay) {
        send(.activityStarted(.nowPlaying), .video(true), .overlay(overlay, seconds: 2))
        #expect(state.overlay == overlay)
        send(.timerFired(.overlay))
        #expect(state.phase == .hidden)
    }

    @Test mutating func aSwipeToTheRightBringsTheIslandBack() {
        send(.activityStarted(.nowPlaying), .video(true))
        #expect(!state.responds(to: .left, rules: rules))
        #expect(send(.swiped(.right)) == [.haptic(.trigger)])
        #expect(state.visibleActivity == .nowPlaying)
        #expect(!state.responds(to: .right, rules: rules))
    }

    @Test(arguments: [SwipeDirection.left, .up])
    mutating func anotherSwipePutsItAwayButOnlyForTheVideo(direction: SwipeDirection) {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .video(true), .swiped(.right))
        #expect(send(.swiped(direction)).contains(.haptic(.trigger)))
        #expect(state.phase == .hidden)
        send(.video(false))
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func theNextVideoHidesItAgain() {
        send(.activityStarted(.nowPlaying), .video(true), .swiped(.right), .video(true))
        #expect(state.phase == .compact)
        send(.video(false), .video(true))
        #expect(state.phase == .hidden)
    }

    @Test mutating func theCardOpensOverAVideoAndSkipsTracks() {
        send(.activityStarted(.nowPlaying), .video(true), .swiped(.down))
        #expect(state.cardPage == .activity(.nowPlaying))
        #expect(send(.swiped(.left)).contains(.skipTrack(.next)))
        send(.swiped(.up))
        #expect(state.phase == .hidden)
    }

    @Test mutating func withNothingToShowTheSwipeLeadsNowhere() {
        send(.video(true))
        #expect(!state.responds(to: .right, rules: rules))
        send(.contentChanged(.agentSessions, isThere: true))
        #expect(send(.swiped(.right)).contains(.recallSessions))
        send(.activityStarted(.agentSessions))
        #expect(state.phase == .compact)
    }
}
