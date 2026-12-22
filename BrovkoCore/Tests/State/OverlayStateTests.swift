import Testing
@testable import BrovkoCore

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
        send(.overlay(.peek, seconds: 2), .overlay(Self.volume, seconds: 1.5), .overlay(.alert(.device), seconds: 5), .overlay(.peek, seconds: 2))
        #expect(state.overlay == Self.volume)
        send(.timerFired(.overlay))
        #expect(state.overlay == .alert(.device))
        send(.timerFired(.overlay))
        #expect(state.overlay == nil)
    }

    @Test mutating func peekIsPointlessOverAnOpenCard() {
        send(.activityStarted(.nowPlaying), .pointerEntered, .clicked, .overlay(.peek, seconds: 2))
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
