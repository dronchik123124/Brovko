import Testing
@testable import LiveNotchCore

struct ActivityStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func activityMakesTheIslandCompact() {
        send(.activityStarted(.nowPlaying))
        #expect(state.phase == .compact)
        send(.activityEnded(.nowPlaying))
        #expect(state.phase == .hidden)
    }

    @Test mutating func hoverOverACompactActivityStaysCompactButRaised() {
        send(.activityStarted(.nowPlaying), .pointerEntered)
        #expect(state.phase == .compact)
        #expect(state.isRaised)
    }

    @Test mutating func newestActivityIsShownFirst() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar))
        #expect(state.visibleActivity == .calendar)
        send(.activityEnded(.calendar))
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func swipeUpTucksTheActivityUntilItsNextEvent() {
        send(.activityStarted(.nowPlaying), .pointerEntered, .swiped(.up))
        #expect(state.visibleActivity == nil)
        send(.pointerExited, .timerFired(.close))
        #expect(state.phase == .hidden)
        send(.activityChanged(.nowPlaying))
        #expect(state.phase == .compact)
    }

    @Test mutating func openCardStillShowsATuckedActivity() {
        send(.activityStarted(.nowPlaying), .pointerEntered, .swiped(.up), .clicked)
        #expect(state.phase == .expanded)
        #expect(state.cardPage == .activity(.nowPlaying))
    }

    @Test mutating func swipeDownInAnOpenCardCyclesActivities() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .swiped(.down))
        #expect(state.cardPage == .activity(.calendar))
        send(.swiped(.down))
        #expect(state.cardPage == .activity(.nowPlaying))
        send(.swiped(.down))
        #expect(state.cardPage == .activity(.calendar))
    }

    @Test mutating func chosenActivityStaysAfterTheCardCloses() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .clicked, .swiped(.down), .swiped(.up))
        #expect(state.visibleActivity == .nowPlaying)
        #expect(state.phase == .compact)
    }

    @Test mutating func cardMovesOnWhenItsActivityEnds() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .clicked, .activityEnded(.calendar))
        #expect(state.phase == .expanded)
        #expect(state.cardPage == .activity(.nowPlaying))
        send(.activityEnded(.nowPlaying))
        #expect(state.phase == .expanded)
        #expect(state.cardPage == .clock)
    }

    @Test mutating func disabledSwipesDoNothing() {
        rules.swipes = []
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered)
        let before = state
        #expect(send(.swiped(.down), .swiped(.up), .swiped(.left)).isEmpty)
        #expect(state == before)
    }

    @Test mutating func islandKnowsWhichSwipesLeadSomewhere() {
        #expect(state.responds(to: .down, rules: rules))
        #expect(!state.responds(to: .up, rules: rules))
        #expect(!state.responds(to: .left, rules: rules))
        send(.activityStarted(.nowPlaying), .clicked)
        #expect(!state.responds(to: .down, rules: rules))
        #expect(state.responds(to: .up, rules: rules))
        #expect(state.phase == .expanded)
    }

    @Test mutating func sidewaysSwipeSkipsOnlyWhenMusicPlays() {
        #expect(send(.swiped(.left)).isEmpty)
        send(.activityStarted(.nowPlaying))
        #expect(send(.swiped(.left)).contains(.skipTrack(.next)))
        #expect(send(.swiped(.right)).contains(.skipTrack(.previous)))
    }

    @Test mutating func sidewaysSwipeGoesOnlyWhereThePlayerCan() {
        send(.activityStarted(.nowPlaying))
        rules.skips = [.next]
        #expect(state.responds(to: .left, rules: rules))
        #expect(!state.responds(to: .right, rules: rules))
        #expect(send(.swiped(.right)).isEmpty)
    }

    @Test mutating func withoutMusicLeftHidesEverythingAndRightBringsItBack() {
        send(.activityStarted(.calendar), .activityStarted(.agentSessions), .pointerEntered)
        #expect(!state.responds(to: .right, rules: rules))
        send(.swiped(.left))
        #expect(state.visibleActivity == nil)
        #expect(!state.responds(to: .left, rules: rules))
        send(.pointerExited, .timerFired(.close))
        #expect(state.phase == .hidden)
        send(.pointerEntered, .swiped(.right))
        #expect(state.phase == .compact)
        #expect(state.visibleActivity == .agentSessions)
    }

    @Test mutating func rightCallsBackTheSessionsThatOnlyTheCardShows() {
        send(.activityStarted(.agentSessions), .contentChanged(.agentSessions, isThere: true))
        #expect(!state.responds(to: .right, rules: rules))
        send(.activityEnded(.agentSessions))
        #expect(send(.swiped(.right)) == [.haptic(.trigger), .recallSessions])
        send(.activityStarted(.agentSessions))
        #expect(state.visibleActivity == .agentSessions)
        send(.swiped(.left))
        #expect(state.visibleActivity == nil)
        #expect(send(.swiped(.right)) == [.haptic(.trigger)])
        #expect(state.visibleActivity == .agentSessions)
        send(.activityEnded(.agentSessions), .contentChanged(.agentSessions, isThere: false))
        #expect(!state.responds(to: .right, rules: rules))
    }

    @Test mutating func rightAlsoBringsBackWhatWentAwayWithASwipeUp() {
        send(.activityStarted(.calendar), .swiped(.up), .swiped(.right))
        #expect(state.visibleActivity == .calendar)
    }

    @Test mutating func whatWasHiddenSidewaysComesBackWithItsNextEvent() {
        send(.activityStarted(.calendar), .activityStarted(.agentSessions), .swiped(.left), .activityChanged(.calendar))
        #expect(state.visibleActivity == .calendar)
        send(.swiped(.left), .attentionRequested)
        #expect(state.visibleActivity == .agentSessions)
        send(.swiped(.left))
        #expect(state.attention == .none)
        #expect(state.visibleActivity == nil)
    }

    @Test mutating func sidewaysSwipeAlsoTakesTheNewsAway() {
        send(.activityStarted(.agentSessions), .overlay(.peek(.agentSessions), seconds: 3), .swiped(.left))
        #expect(state.overlay == nil)
        #expect(state.visibleActivity == nil)
    }

    @Test mutating func sidewaysSwipesLeaveAnOpenCardWithoutMusicAlone() {
        send(.activityStarted(.agentSessions), .clicked)
        let before = state
        #expect(send(.swiped(.left), .swiped(.right)).isEmpty)
        #expect(state == before)
    }

    @Test mutating func whileMusicPlaysSidewaysSwipesNeverHideTheIsland() {
        send(.activityStarted(.agentSessions), .activityStarted(.nowPlaying), .swiped(.left))
        #expect(state.visibleActivity == .nowPlaying)
        rules.skips = []
        #expect(send(.swiped(.left)).isEmpty)
        rules.swipes.remove(.skipMedia)
        #expect(send(.swiped(.left)).isEmpty)
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func aNewScreenJoinsWhatAlreadyGoesOn() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar))
        state = IslandState(after: state)
        #expect(state.phase == .compact)
        #expect(state.visibleActivity == .calendar)
        send(.activityEnded(.calendar))
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func aDismissedActivityStaysDismissedOnTheNextScreen() {
        send(.activityStarted(.calendar), .activityStarted(.nowPlaying), .swiped(.up))
        #expect(state.visibleActivity == .calendar)
        state = IslandState(after: state)
        #expect(state.visibleActivity == .calendar)
        #expect(state.openness == .closed)
        send(.activityChanged(.nowPlaying))
        #expect(state.visibleActivity == .nowPlaying)
    }

    @Test mutating func swipeLeadsFromTheIdlePageToAnActivityThatStartedLater() {
        send(.pointerEntered, .clicked, .activityStarted(.nowPlaying))
        #expect(state.cardPage == .clock)
        #expect(state.responds(to: .down, rules: rules))
        send(.swiped(.down))
        #expect(state.cardPage == .activity(.nowPlaying))
        #expect(!state.responds(to: .down, rules: rules))
    }
}
