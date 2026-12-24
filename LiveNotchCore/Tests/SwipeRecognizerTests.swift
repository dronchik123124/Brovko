import Testing
@testable import LiveNotchCore

struct SwipeRecognizerTests {
    var recognizer = SwipeRecognizer()
    var time = 0.0
    var allowed = Set(SwipeDirection.allCases)

    mutating func send(_ phase: SwipeRecognizer.Phase, dx: Double = 0, dy: Double = 0) -> SwipeRecognizer.Output {
        time += 1.0 / 120
        let allowed = allowed
        return recognizer.handle(.init(phase: phase, dx: dx, dy: dy, time: time)) { allowed.contains($0) }
    }

    @Test mutating func slowPullFollowsTheFingersAndThenTriggersOnce() {
        #expect(send(.began) == .ignored)
        #expect(send(.changed, dy: 10) == .dragging(.down, distance: 10))
        #expect(send(.changed, dy: 10) == .dragging(.down, distance: 20))
        #expect(send(.changed, dy: 25) == .swiped(.down))
        for _ in 0..<20 { #expect(send(.changed, dy: 25) == .ignored) }
        #expect(send(.ended) == .ignored)
    }

    @Test mutating func momentumNeverTriggers() {
        _ = send(.began)
        #expect(send(.changed, dx: -50) == .swiped(.left))
        _ = send(.ended)
        for _ in 0..<60 { #expect(send(.momentum, dx: -80) == .ignored) }
        #expect(send(.began) == .ignored)
        #expect(send(.changed, dx: -50) == .swiped(.left))
    }

    @Test mutating func shortPullIsReleased() {
        _ = send(.began)
        _ = send(.changed, dy: 9)
        for _ in 0..<20 { _ = send(.changed, dy: 0.2) }
        #expect(send(.ended) == .released)
    }

    @Test mutating func quickFlickTriggersBeforeTheFullDistance() {
        _ = send(.began)
        _ = send(.changed, dy: -14)
        _ = send(.changed, dy: -14)
        _ = send(.changed, dy: -13)
        #expect(send(.ended) == .swiped(.up))
    }

    @Test(arguments: [[24], [8, 8, 8], [2, 12, 10], [6, 6, 6, 6, 6, 6]] as [[Double]])
    mutating func shortFlickIsEnoughWhenItIsFast(steps: [Double]) {
        _ = send(.began)
        for step in steps { _ = send(.changed, dy: step) }
        #expect(send(.ended) == .swiped(.down))
    }

    /// Times of a real run, where the events came every 10 ms.
    @Test mutating func waitForTheFirstMovementDoesNotSlowTheFlickDown() {
        for (step, dy) in [0.0, 7, 7, 7].enumerated() {
            _ = recognizer.handle(.init(phase: step == 0 ? .began : .changed, dy: dy, time: Double(step) * 0.01)) { _ in true }
        }
        #expect(recognizer.handle(.init(phase: .ended, time: 0.04)) { _ in true } == .swiped(.down))
    }

    @Test mutating func fingersThatStopBeforeLiftingDoNotFlick() {
        _ = send(.began)
        for _ in 0..<3 { _ = send(.changed, dy: 10) }
        time += 0.2
        #expect(send(.ended) == .released)
    }

    @Test mutating func flickCountsAfterTheFingersRested() {
        _ = send(.began)
        for _ in 0..<4 { _ = send(.changed, dy: 2) }
        time += 0.3
        for _ in 0..<2 { _ = send(.changed, dy: 10) }
        #expect(send(.ended) == .swiped(.down))
    }

    @Test mutating func directionIsLockedToTheFirstAxis() {
        _ = send(.began)
        _ = send(.changed, dx: 2, dy: 8)
        #expect(send(.changed, dx: 60, dy: 1) == .dragging(.down, distance: 9))
    }

    @Test mutating func turningBackChangesTheDirection() {
        _ = send(.began)
        _ = send(.changed, dy: 12)
        #expect(send(.changed, dy: -20) == .dragging(.up, distance: 8))
    }

    @Test mutating func directionThatDoesNothingIsNotFollowed() {
        allowed = [.down]
        _ = send(.began)
        #expect(send(.changed, dy: -80) == .ignored)
        #expect(send(.changed, dy: 100) == .dragging(.down, distance: 20))
        #expect(send(.changed, dy: -30) == .released)
        #expect(send(.ended) == .ignored)
    }

    @Test mutating func eventsWithoutABeginningAreIgnored() {
        #expect(send(.changed, dy: 100) == .ignored)
        #expect(send(.ended) == .ignored)
    }

    @Test mutating func cancelledTouchLetsTheShapeGo() {
        _ = send(.began)
        _ = send(.changed, dy: 20)
        #expect(send(.cancelled) == .released)
    }

    @Test func aListKeepsATouchOnlyWhenItHasSomewhereToScroll() {
        // As in an event: a movement down is positive and shows what is above
        let atTheTop = { (dy: Double) in dy < 0 }, atTheEnd = { (dy: Double) in dy > 0 }
        var touches = [TouchRouter](repeating: TouchRouter(hasList: true), count: 4)
        #expect(touches[0].move(dx: 0, dy: -8, canScroll: atTheTop) == .list)
        #expect(touches[1].move(dx: 0, dy: 8, canScroll: atTheTop) == .island)
        #expect(touches[2].move(dx: 0, dy: -8, canScroll: atTheEnd) == .island)
        #expect(touches[3].move(dx: 0, dy: 8, canScroll: atTheEnd) == .list)
    }

    @Test func aTouchToTheSideIsNeverForTheList() {
        var touch = TouchRouter(hasList: true)
        #expect(touch.move(dx: 9, dy: 2) { _ in true } == .island)
    }

    @Test func aCrookedStartDoesNotDecideYet() {
        var touch = TouchRouter(hasList: true)
        #expect(touch.move(dx: 0, dy: 0) { _ in true } == nil)
        #expect(touch.move(dx: 2, dy: 0) { _ in true } == nil)
        #expect(touch.move(dx: 1, dy: -3) { _ in true } == nil)
        #expect(touch.move(dx: 0, dy: -4) { $0 < 0 } == .list)
    }

    /// A list that comes to its end does not close the card, and the rest of a swipe does not scroll the list.
    @Test func theOwnerStaysTillTheNextTouch() {
        var scroll = TouchRouter(hasList: true), swipe = TouchRouter(hasList: true)
        #expect(scroll.move(dx: 0, dy: -8) { _ in true } == .list)
        #expect(swipe.move(dx: 0, dy: -8) { _ in false } == .island)
        for _ in 0..<20 {
            #expect(scroll.move(dx: 0, dy: -30) { _ in false } == .list)
            #expect(swipe.move(dx: 0, dy: 30) { _ in true } == .island)
        }
    }

    /// A swipe may bring a page with a list right under the pointer, and the fingers are still on their way.
    @Test func aTouchThatStartedWithoutAListIsNotForTheNextOne() {
        var touch = TouchRouter(hasList: false)
        for _ in 0..<20 { #expect(touch.move(dx: 0, dy: -4) { _ in true } == .island) }
    }

    @Test func fingersThatHardlyMovedLeaveEverythingToTheList() {
        var touch = TouchRouter(hasList: true)
        #expect(touch.move(dx: 0, dy: 2) { _ in false } == nil)
        #expect(touch.move(dx: 0, dy: 0, isLast: true) { _ in false } == .list)
        // So does the momentum after them
        #expect(touch.move(dx: 0, dy: 40) { _ in false } == .list)
    }

    @Test func rubberBandResistsMoreAndMore() {
        let steps = stride(from: 0.0, through: 400, by: 20).map { rubberBand($0, limit: 60) }
        let gains = zip(steps, steps.dropFirst()).map { $1 - $0 }
        #expect(gains.allSatisfy { $0 > 0 })
        #expect(zip(gains, gains.dropFirst()).allSatisfy { $1 < $0 })
        #expect(steps.last! < 60)
        #expect(rubberBand(-30, limit: 60) == -rubberBand(30, limit: 60))
    }
}
