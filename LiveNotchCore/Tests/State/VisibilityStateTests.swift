import Testing
@testable import LiveNotchCore

struct VisibilityStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test mutating func pauseHidesEverythingAndKeepsTheActivities() {
        send(.activityStarted(.nowPlaying), .pointerEntered, .clicked, .clicked)
        #expect(send(.paused(true)).contains(.releaseKeyboard))
        #expect(state.phase == .hidden)
        send(.pointerEntered, .clicked, .overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hidden)
        #expect(state.overlay == nil)
        send(.paused(false))
        #expect(state.phase == .compact)
    }

    @Test mutating func fullscreenHidesActivitiesButNotTheHud() {
        send(.activityStarted(.nowPlaying), .concealed(true))
        #expect(state.phase == .hidden)
        send(.pointerEntered)
        #expect(state.phase == .hidden)
        send(.overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hud)
        send(.timerFired(.overlay), .concealed(false))
        #expect(state.phase == .compact)
    }

    /// Mission Control is over in a moment, and nobody should miss an alert because of it.
    @Test mutating func whatComesDuringMissionControlIsShownAfterwards() {
        send(.activityStarted(.nowPlaying), .concealed(true, briefly: true))
        #expect(send(.overlay(.alert(.focus), seconds: 5)).isEmpty)
        #expect(state.phase == .hidden)
        #expect(send(.concealed(false)) == [.startTimer(.overlay, 5)])
        #expect(state.phase == .peek)
        send(.timerFired(.overlay))
        #expect(state.phase == .compact)
    }

    @Test mutating func anAlertCutShortByMissionControlComesBack() {
        send(.overlay(.alert(.focus), seconds: 5))
        #expect(send(.concealed(true, briefly: true)).contains(.cancelTimer(.overlay)))
        #expect(state.phase == .hidden)
        send(.overlay(Self.volume, seconds: 1.5))
        #expect(state.phase == .hud)
        // The volume bar ends before Mission Control does
        send(.timerFired(.overlay))
        #expect(state.phase == .hidden)
        #expect(send(.concealed(false)) == [.startTimer(.overlay, 5)])
        #expect(state.overlay == .alert(.focus))
    }

    @Test mutating func aVolumeBarOutlivesMissionControl() {
        send(.concealed(true, briefly: true), .overlay(.alert(.focus), seconds: 5), .overlay(Self.volume, seconds: 1.5))
        #expect(send(.concealed(false)).isEmpty)
        #expect(state.phase == .hud)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.focus))
    }

    /// Also when it was picked in Mission Control.
    @Test(arguments: [false, true])
    mutating func fullscreenDoesNotKeepTheNews(startsBriefly: Bool) {
        send(.overlay(.alert(.focus), seconds: 5), .concealed(true, briefly: startsBriefly))
        send(.concealed(true), .overlay(.alert(.focus), seconds: 5))
        #expect(send(.concealed(false)).isEmpty)
        #expect(state.phase == .hidden)
    }

    @Test mutating func pauseDoesNotKeepTheNewsEither() {
        send(.concealed(true, briefly: true), .overlay(.alert(.focus), seconds: 5), .paused(true), .concealed(false))
        #expect(send(.paused(false)).isEmpty)
        #expect(state.phase == .hidden)
    }

    @Test mutating func previewPlaysWithoutThePointer() {
        #expect(send(.preview(.open)).contains { $0.isTimer(.endPreview) })
        #expect(state.phase == .expanded)
        send(.pointerExited)
        #expect(state.phase == .expanded)
        send(.timerFired(.endPreview))
        #expect(state.phase == .hidden)
    }

    @Test mutating func pointerTakesOverAPreview() {
        send(.preview(.open), .pointerEntered, .timerFired(.endPreview))
        #expect(state.phase == .expanded)
        send(.pointerExited, .timerFired(.close))
        #expect(state.phase == .hidden)
    }

    @Test mutating func hoverPreviewDropsBack() {
        send(.preview(.hover))
        #expect(state.phase == .hover)
        send(.timerFired(.endPreview))
        #expect(state.phase == .hidden)
    }

    @Test(arguments: [
        (IslandEvent.concealed(true), IslandEvent.concealed(false)), (.concealed(true, briefly: true), .concealed(false)), (.paused(true), .paused(false)),
    ])
    mutating func pointerThatStayedOnTheNotchIsNoticedAgainAfterwards(hide: IslandEvent, show: IslandEvent) {
        send(.pointerEntered, hide)
        #expect(!state.isPointerInside)
        send(show, .pointerEntered)
        #expect(state.phase == .hover)
    }
}
