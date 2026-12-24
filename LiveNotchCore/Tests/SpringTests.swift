import SwiftUI
import Testing
@testable import LiveNotchCore

struct SpringTests {
    static let shapes: [(duration: Double, bounce: Double)] = [
        (0.35, 0.35), (0.45, 0.22), (0.38, 0.12), (0.30, 0.10), (0.40, 0.45), (0.25, 0), (0.4, 0.00005),
    ]

    @Test(arguments: shapes)
    func matchesTheSystemSpring(duration: Double, bounce: Double) {
        let ours = SpringCurve(duration: duration, bounce: bounce)
        let system = SwiftUI.Spring(duration: duration, bounce: bounce)
        for step in 0...60 {
            let time = Double(step) / 60
            let result = ours.advance(value: 0, velocity: 300, target: 100, by: time)
            #expect(abs(result.value - system.value(target: 100, initialVelocity: 300, time: time)) < 0.02)
            #expect(abs(result.velocity - system.velocity(target: 100, initialVelocity: 300, time: time)) < 0.5)
        }
    }

    @Test(arguments: shapes)
    func doesNotDependOnTheFrameRate(duration: Double, bounce: Double) {
        let spring = SpringCurve(duration: duration, bounce: bounce)
        let whole = spring.advance(value: 10, velocity: -40, target: 90, by: 0.2)
        var stepped = (value: 10.0, velocity: -40.0)
        for _ in 0..<24 {
            stepped = spring.advance(value: stepped.value, velocity: stepped.velocity, target: 90, by: 0.2 / 24)
        }
        #expect(abs(whole.value - stepped.value) < 1e-9)
        #expect(abs(whole.velocity - stepped.velocity) < 1e-7)
    }

    @Test func bouncySpringOvershootsAndCalmOneDoesNot() {
        func peak(bounce: Double) -> Double {
            var value = SpringValue(0)
            value.animate(to: 100, with: SpringCurve(duration: 0.4, bounce: bounce))
            return (0..<240).reduce(0) { best, _ in
                value.advance(by: 1.0 / 120)
                return max(best, value.value)
            }
        }
        #expect(peak(bounce: 0.35) > 103)
        #expect(peak(bounce: 0) <= 100)
    }

    @Test func turningAroundKeepsPositionAndVelocity() {
        var value = SpringValue(185)
        value.animate(to: 420, with: SpringCurve(duration: 0.45, bounce: 0.22))
        for _ in 0..<12 { value.advance(by: 1.0 / 120) }
        let before = value
        value.animate(to: 185, with: SpringCurve(duration: 0.38, bounce: 0.12))
        #expect(value.value == before.value)
        #expect(value.velocity == before.velocity)
        #expect(value.velocity > 0)
        value.advance(by: 1.0 / 120)
        #expect(value.value > before.value)
    }

    @Test func aHundredInterruptionsNeverJump() {
        var random = SeededRandom(seed: 7)
        var value = SpringValue(185)
        let frame = 1.0 / 120
        let fastest = 2 * Double.pi / 0.2
        let strongestPull = fastest * fastest * 400 + 2 * fastest * 8000
        for _ in 0..<100 {
            let spring = SpringCurve(duration: .random(in: 0.2...0.6, using: &random), bounce: .random(in: 0...0.45, using: &random))
            value.animate(to: Bool.random(using: &random) ? 420 : 185, with: spring, after: Bool.random(using: &random) ? 0.05 : 0)
            for _ in 0..<Int.random(in: 1...20, using: &random) {
                let before = value
                value.advance(by: frame)
                let predicted = before.value + before.velocity * frame
                #expect(abs(value.value - predicted) <= strongestPull * frame * frame)
                #expect((100...520).contains(value.value))
            }
        }
    }

    @Test func delayedMoveKeepsThePreviousOneGoing() {
        var value = SpringValue(0)
        value.animate(to: 100, with: SpringCurve(duration: 0.4, bounce: 0))
        value.advance(by: 0.05)
        let early = value.value
        value.animate(to: 0, with: SpringCurve(duration: 0.4, bounce: 0), after: 0.05)
        #expect(value.destination == 0)
        value.advance(by: 0.04)
        #expect(value.value > early)
        #expect(value.target == 100)
        value.advance(by: 0.02)
        #expect(value.target == 0)
        value.advance(by: 3)
        #expect(value.isSettled(within: 0.01))
    }

    @Test func pushReturnsToTheSamePlace() {
        var value = SpringValue(50, spring: SpringCurve(duration: 0.4, bounce: 0.45))
        value.push(velocity: 200)
        value.advance(by: 0.05)
        #expect(value.value > 50)
        value.advance(by: 4)
        #expect(abs(value.value - 50) < 0.01)
    }
}

/// Swift's own generator cannot be seeded, and a failing random test has to be repeatable.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
