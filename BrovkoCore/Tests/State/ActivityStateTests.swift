import Testing
@testable import BrovkoCore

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
        #expect(state.cardActivity == .nowPlaying)
    }

    @Test mutating func swipeDownInAnOpenCardCyclesActivities() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .swiped(.down))
        #expect(state.cardActivity == .calendar)
        send(.swiped(.down))
        #expect(state.cardActivity == .nowPlaying)
        send(.swiped(.down))
        #expect(state.cardActivity == .calendar)
    }

    @Test mutating func chosenActivityStaysAfterTheCardCloses() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .clicked, .swiped(.down), .swiped(.up))
        #expect(state.visibleActivity == .nowPlaying)
        #expect(state.phase == .compact)
    }

    @Test mutating func cardMovesOnWhenItsActivityEnds() {
        send(.activityStarted(.nowPlaying), .activityStarted(.calendar), .pointerEntered, .clicked, .activityEnded(.calendar))
        #expect(state.phase == .expanded)
        #expect(state.cardActivity == .nowPlaying)
        send(.activityEnded(.nowPlaying))
        #expect(state.phase == .expanded)
        #expect(state.cardActivity == nil)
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

    @Test mutating func swipeLeadsFromTheIdlePageToAnActivityThatStartedLater() {
        send(.pointerEntered, .clicked, .activityStarted(.nowPlaying))
        #expect(state.cardActivity == nil)
        #expect(state.responds(to: .down, rules: rules))
        send(.swiped(.down))
        #expect(state.cardActivity == .nowPlaying)
        #expect(!state.responds(to: .down, rules: rules))
    }
}
