import Testing
@testable import LiveNotchCore

struct CardPageTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    private mutating func fill(_ kinds: ActivityKind...) {
        for kind in kinds { send(.contentChanged(kind, isThere: true)) }
    }

    @Test(arguments: IdleActivity.allCases)
    mutating func withNothingToShowTheCardIsAClock(idle: IdleActivity) {
        rules.idle = idle
        send(.pointerEntered, .clicked)
        #expect(state.cardPage == .clock)
        #expect(state.cardPages(rules).isEmpty)
        #expect(!state.responds(to: .down, rules: rules))
    }

    @Test(arguments: [
        (IdleActivity.nothing, CardPage.clock), (.playing, .activity(.nowPlaying)), (.calendar, .activity(.calendar)), (.duo, .duo),
        (.mostRecent, .clock),
    ])
    mutating func aQuietIslandOpensTheChosenPage(idle: IdleActivity, page: CardPage) {
        rules.idle = idle
        fill(.nowPlaying, .calendar)
        #expect(state.phase == .hidden)
        send(.pointerEntered, .clicked)
        #expect(state.cardPage == page)
    }

    @Test mutating func theMostRecentPageIsTheLastThatLeftAndStillHasSomethingToShow() {
        fill(.nowPlaying, .calendar)
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .activityEnded(.calendar), .activityEnded(.nowPlaying))
        send(.activityStarted(.agentSessions), .activityEnded(.agentSessions), .clicked)
        #expect(state.cardPage == .activity(.nowPlaying))
        send(.contentChanged(.nowPlaying, isThere: false))
        #expect(state.cardPage == .activity(.calendar))
        send(.contentChanged(.calendar, isThere: false))
        #expect(state.cardPage == .clock)
        #expect(state.phase == .expanded)
    }

    @Test(arguments: IdleActivity.allCases)
    mutating func finishedSessionsStayInTheCard(idle: IdleActivity) {
        rules.idle = idle
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions))
        fill(.nowPlaying, .agentSessions)
        send(.activityEnded(.agentSessions))
        #expect(state.visibleActivity == .nowPlaying)
        #expect(state.cardPages(rules) == [.activity(.nowPlaying), .activity(.agentSessions)])
        send(.activityEnded(.nowPlaying), .clicked)
        #expect(state.cardPage == .activity(.agentSessions))
        // The music that left before them is still the most recent thing to come back to
        #expect(state.cardPages(rules).contains(.activity(.nowPlaying)) == [.mostRecent, .playing, .duo].contains(idle))
        send(.contentChanged(.agentSessions, isThere: false))
        #expect(!state.cardPages(rules).contains(.activity(.agentSessions)))
        #expect(state.cardPage != .activity(.agentSessions))
    }

    @Test mutating func aChosenPageStaysFromOneTurnOfAChatToTheNext() {
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions))
        fill(.agentSessions)
        send(.clicked, .pagePicked(.activity(.nowPlaying)), .clickedOutside)
        send(.activityEnded(.agentSessions), .activityStarted(.agentSessions))
        #expect(state.visibleActivity == .nowPlaying)
        // A chat after a long silence is new again
        send(.activityEnded(.agentSessions), .contentChanged(.agentSessions, isThere: false), .activityStarted(.agentSessions))
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test mutating func whatGoesOnComesFirstAndTheChosenPageLast() {
        rules.idle = .duo
        fill(.nowPlaying, .calendar)
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions), .clicked)
        #expect(state.cardPages(rules) == [.activity(.agentSessions), .activity(.nowPlaying), .duo])
        #expect(state.cardPage == .activity(.agentSessions))
        send(.swiped(.down), .swiped(.down))
        #expect(state.cardPage == .duo)
        send(.swiped(.down))
        #expect(state.cardPage == .activity(.agentSessions))
    }

    @Test mutating func duoNeedsBothHalves() {
        rules.idle = .duo
        fill(.nowPlaying, .calendar)
        send(.clicked)
        #expect(state.cardPage == .duo)
        #expect(state.cardPage?.shows(.nowPlaying) == true)
        #expect(state.cardPage?.shows(.agentSessions) == false)
        send(.contentChanged(.calendar, isThere: false))
        #expect(state.cardPage == .activity(.nowPlaying))
        send(.activityStarted(.nowPlaying))
        #expect(state.cardPages(rules) == [.activity(.nowPlaying)])
    }

    @Test mutating func aPageForQuietTimesDoesNotChangeTheClosedIsland() {
        rules.idle = .calendar
        fill(.calendar)
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions), .clicked, .swiped(.down))
        send(.swiped(.down))
        #expect(state.cardPage == .activity(.calendar))
        send(.clickedOutside)
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func anActivityThatEndsStaysInTheCardWhileItHasSomethingToShow() {
        fill(.nowPlaying)
        send(.activityStarted(.nowPlaying), .activityStarted(.agentSessions), .clicked, .pagePicked(.activity(.nowPlaying)))
        send(.activityEnded(.nowPlaying))
        #expect(state.cardPage == .activity(.nowPlaying))
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test mutating func aPickedPageHasToBeThere() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar))
        send(.pagePicked(.activity(.nowPlaying)))
        #expect(state.visibleActivity == .calendar)
        send(.clicked, .pagePicked(.duo))
        #expect(state.cardPage == .activity(.calendar))
        send(.pagePicked(.activity(.nowPlaying)), .clickedOutside)
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func sidewaysSwipesReachAPausedPlayerOnlyInItsCard() {
        rules.idle = .playing
        fill(.nowPlaying)
        #expect(send(.swiped(.left)).isEmpty)
        send(.clicked)
        #expect(send(.swiped(.left)).contains(.skipTrack(.next)))
    }

    @Test mutating func aNewScreenKnowsWhatTheCardCanShow() {
        fill(.nowPlaying)
        send(.activityStarted(.nowPlaying), .activityEnded(.nowPlaying))
        state = IslandState(after: state)
        send(.clicked)
        #expect(state.cardPage == .activity(.nowPlaying))
        rules.idle = .calendar
        state = IslandState()
        fill(.calendar)
        state = IslandState(after: state)
        send(.clicked)
        #expect(state.cardPage == .activity(.calendar))
    }
}
