import Testing
@testable import BrovkoCore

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

    @Test(arguments: [IslandEvent.concealed, IslandEvent.paused])
    mutating func pointerThatStayedOnTheNotchIsNoticedAgainAfterwards(hide: @Sendable (Bool) -> IslandEvent) {
        send(.pointerEntered, hide(true))
        #expect(!state.isPointerInside)
        send(hide(false), .pointerEntered)
        #expect(state.phase == .hover)
    }
}
