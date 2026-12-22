import Testing
@testable import BrovkoCore

struct LevelKeeperTests {
    var keeper = LevelKeeper()
    var time = 0.0

    /// By default the presses are so far apart that every device had the time to answer.
    @discardableResult
    private mutating func press(up: Bool, isFine: Bool = false, reading: Double, after pause: Double = 1) -> LevelKeeper.Step {
        time += pause
        return keeper.press(up: up, isFine: isFine, reading: reading, at: time)
    }

    @Test(arguments: [
        (0.5, true, 0.5625), (0.5, false, 0.4375),
        // Automatic brightness leaves odd numbers behind. These pairs come from macOS itself.
        (0.5587, true, 0.625), (0.3462, true, 0.375), (0.3462, false, 0.25), (0.5587, false, 0.5), (0.52, false, 0.4375),
        (0.97, true, 1), (0.02, false, 0),
    ])
    mutating func movesAlongTheGrid(from: Double, up: Bool, to: Double) {
        #expect(press(up: up, reading: from) == LevelKeeper.Step(level: to))
    }

    @Test mutating func aFineStepIsAQuarter() {
        #expect(press(up: true, isFine: true, reading: 0.5).level == 0.515625)
        #expect(press(up: false, isFine: true, reading: 0.25).level == 0.234375)
    }

    @Test mutating func sixteenPressesGoAllTheWay() {
        var level = 0.0
        for _ in 0..<16 { level = press(up: true, reading: level).level }
        #expect(level == 1)
        #expect(press(up: true, reading: level) == LevelKeeper.Step(level: 1, limit: .upper))
        for _ in 0..<16 { level = press(up: false, reading: level).level }
        #expect(level == 0)
        #expect(press(up: false, reading: level) == LevelKeeper.Step(level: 0, limit: .lower))
    }

    @Test mutating func theWayToTheEndIsNotAPushYet() {
        #expect(press(up: true, reading: 0.9375).limit == nil)
        #expect(press(up: true, reading: 0.99) == LevelKeeper.Step(level: 1))
    }

    /// The device rounds to its own steps, so the answer is never exactly what was asked.
    @Test(arguments: [4.0, 5, 7, 10, 23, 100])
    mutating func coarseDeviceNeverGetsStuck(steps: Double) {
        for up in [true, false] {
            var actual = up ? 0.0 : 1.0
            for count in 1...16 {
                let step = press(up: up, reading: actual)
                #expect(step == LevelKeeper.Step(level: up ? Double(count) / 16 : 1 - Double(count) / 16))
                actual = (step.level * steps).rounded() / steps
                keeper.answered(actual)
                #expect(keeper.level(for: actual, at: time + 1) == step.level)
            }
            #expect(actual == (up ? 1 : 0))
            #expect(press(up: up, reading: actual).limit != nil)
            #expect(keeper.isObeyed)
        }
    }

    @Test mutating func fineStepsSurviveARoundingDevice() {
        var actual = 0.5
        for count in 1...12 {
            let step = press(up: true, isFine: true, reading: actual)
            #expect(abs(step.level - (0.5 + Double(count) / 64)) < 0.001)
            actual = step.level - 0.0045
            keeper.answered(actual)
        }
    }

    @Test mutating func wirelessDeviceMayAnswerLate() {
        let step = press(up: true, reading: 0.5)
        keeper.answered(0.5)
        #expect(step.level == 0.5625)
        #expect(press(up: true, reading: 0.5624).level == 0.625)
        #expect(keeper.isObeyed)
    }

    @Test mutating func deafDeviceGivesTheKeysBackAfterAFewPresses() {
        for _ in 0..<4 {
            press(up: true, reading: 0.5)
            keeper.answered(0.5)
        }
        #expect(keeper.isObeyed)
        press(up: true, reading: 0.5)
        #expect(!keeper.isObeyed)
        keeper.forget()
        #expect(keeper.isObeyed)
    }

    @Test mutating func aHeldKeyRunsAheadOfASlowDevice() {
        // The device reports the old level for a while and then slides to the new one
        for (count, reading) in [0.5, 0.5, 0.5, 0.52, 0.55, 0.6].enumerated() {
            let step = press(up: true, reading: reading, after: 0.083)
            #expect(step.level == 0.5 + Double(count + 1) / 16)
            keeper.answered(reading)
        }
        #expect(keeper.isObeyed)
    }

    @Test mutating func aHeldKeyFindsADeafDeviceWithinASecond() {
        for _ in 0..<14 {
            press(up: true, isFine: true, reading: 0.5, after: 0.083)
            keeper.answered(0.5)
        }
        #expect(!keeper.isObeyed)
    }

    @Test mutating func pressingAtTheEndIsNotDisobedience() {
        for _ in 0..<20 { press(up: true, reading: 1) }
        #expect(keeper.isObeyed)
        // Some devices report a little less than 1 at full volume
        for _ in 0..<20 {
            press(up: true, reading: 0.98)
            keeper.answered(0.98)
        }
        #expect(keeper.isObeyed)
        #expect(press(up: true, reading: 0.98).limit == .upper)
    }

    @Test mutating func anErrorGivesTheKeysBackAtOnce() {
        press(up: true, reading: 0.5)
        keeper.answered(nil)
        #expect(!keeper.isObeyed)
    }

    @Test mutating func aChangeFromOutsideIsTheNewStart() {
        press(up: true, reading: 0.5)
        #expect(press(up: true, reading: 0.2).level == 0.25)
        #expect(press(up: false, reading: 0.8).level == 0.6875)
    }

    @Test mutating func brokenReadingDoesNotLeaveTheRange() {
        #expect(press(up: true, reading: -3).level == 0.0625)
        #expect(press(up: true, reading: 9).level == 1)
        #expect((0...1).contains(press(up: true, reading: .nan).level))
    }
}
