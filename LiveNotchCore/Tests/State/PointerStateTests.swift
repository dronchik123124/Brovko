import Testing
@testable import LiveNotchCore

struct PointerStateTests: IslandStateSuite {
    var state = IslandState()
    var rules = IslandRules()

    @Test func nothingIsShownAtRest() {
        #expect(state.phase == .hidden)
    }

    @Test mutating func hoverRaisesTheIslandAndTapsTheTrackpad() {
        let effects = send(.pointerEntered)
        #expect(state.phase == .hover)
        #expect(effects.contains(.haptic(.bump)))
    }

    @Test mutating func leavingAHoveredIslandLowersItAfterAPause() {
        send(.pointerEntered)
        let effects = send(.pointerExited)
        #expect(state.phase == .hover)
        #expect(effects.contains(.startTimer(.close, rules.hoverCloseDelay)))
        send(.timerFired(.close))
        #expect(state.phase == .hidden)
    }

    @Test mutating func clickOpensTheCard() {
        send(.pointerEntered, .clicked)
        #expect(state.phase == .expanded)
    }

    @Test mutating func openingNeverTakesTheKeyboard() {
        rules.expandOnHover = true
        var effects = send(.pointerEntered, .timerFired(.openOnHover))
        #expect(state.phase == .expanded)
        effects += send(.escapePressed, .pointerExited, .pointerEntered, .clicked)
        #expect(!effects.contains(.takeKeyboard))
    }

    @Test mutating func clickInsideTheCardTakesTheKeyboardAndClosingGivesItBack() {
        send(.pointerEntered, .clicked)
        #expect(send(.clicked).contains(.takeKeyboard))
        #expect(state.holdsKeyboard)
        #expect(!send(.clicked).contains(.takeKeyboard))
        #expect(send(.escapePressed).contains(.releaseKeyboard))
        #expect(!state.holdsKeyboard)
        #expect(state.phase != .expanded)
    }

    @Test mutating func leavingTheCardClosesItAfterAPause() {
        send(.pointerEntered, .clicked)
        let effects = send(.pointerExited)
        #expect(state.phase == .expanded)
        #expect(effects.contains(.startTimer(.close, rules.cardCloseDelay)))
        send(.timerFired(.close))
        #expect(state.phase == .hidden)
    }

    @Test mutating func comingBackDuringThePauseKeepsTheCardOpen() {
        send(.pointerEntered, .clicked, .pointerExited)
        #expect(send(.pointerEntered).contains(.cancelTimer(.close)))
        send(.timerFired(.close))
        #expect(state.phase == .expanded)
    }

    @Test mutating func comingBackWhileTheCardIsClosingOpensItAgain() {
        send(.pointerEntered, .clicked, .pointerExited, .timerFired(.close))
        send(.pointerEntered)
        #expect(state.phase == .expanded)
    }

    @Test mutating func comingBackLaterOnlyHovers() {
        send(.pointerEntered, .clicked, .pointerExited, .timerFired(.close), .timerFired(.reopen), .pointerEntered)
        #expect(state.phase == .hover)
    }

    @Test mutating func closingOnPurposeDoesNotReopenUnderThePointer() {
        send(.pointerEntered, .clicked, .swiped(.up), .pointerExited, .pointerEntered)
        #expect(state.phase == .hover)
    }

    @Test mutating func clickOutsideClosesTheCard() {
        send(.pointerEntered, .clicked, .clickedOutside)
        #expect(state.phase == .hidden)
        #expect(send(.clickedOutside).isEmpty)
    }

    @Test mutating func hoverOpensOnlyWhenAskedTo() {
        #expect(!send(.pointerEntered).contains { $0.isTimer(.openOnHover) })
        send(.pointerExited, .timerFired(.close))
        rules.expandOnHover = true
        #expect(send(.pointerEntered).contains { $0.isTimer(.openOnHover) })
        #expect(send(.pointerExited).contains(.cancelTimer(.openOnHover)))
        #expect(state.phase == .hover)
        #expect(send(.pointerEntered).contains { $0.isTimer(.openOnHover) })
    }

    @Test mutating func pointerThatComesDuringAHoverPreviewStillOpensTheCard() {
        rules.expandOnHover = true
        send(.preview(.hover))
        #expect(send(.pointerEntered).contains { $0.isTimer(.openOnHover) })
    }
}
