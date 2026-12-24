import Foundation

/// Finds the next level for a key press and notices a device that does not listen.
public struct LevelKeeper: Equatable, Sendable {
    public struct Step: Equatable, Sendable {
        public var level: Double
        /// Set when there was nowhere left to go.
        public var limit: HUD.Limit?

        init(level: Double, limit: HUD.Limit? = nil) {
            self.level = level
            self.limit = limit
        }
    }

    private struct Request: Equatable, Sendable {
        var level: Double
        var isUp: Bool
        /// In fine steps.
        var distance: Double
        var time: Double
        /// What the device said before the request and after it.
        var before: Double
        var answer: Double?
    }

    static let steps = 16.0
    static let fineSteps = 64.0
    /// How far to go in vain, in fine steps. One press without an effect proves nothing:
    /// a device with four real levels ignores three whole steps in a row.
    static let patience = 16.0
    /// A held key repeats faster than a wireless device can answer.
    static let patienceTime = 1.0
    /// Some devices get to the new level gradually, and until then their answer means nothing.
    static let settleTime = 0.4
    private static let lateAnswer = 0.5 / fineSteps
    private static let sameLevel = 1e-4

    private var last: Request?
    /// The way the device was asked to go and did not, in fine steps.
    private var missed = 0.0
    private var firstMiss = 0.0
    /// False once the device failed to follow. The keys belong to macOS again until `forget`.
    public private(set) var isObeyed = true

    public init() {}

    public mutating func press(up isUp: Bool, isFine: Bool, reading: Double, at time: Double) -> Step {
        let reading = Self.clean(reading)
        countMisses(isUp: isUp, reading: reading, at: time)
        let current = level(for: reading, at: time)
        if isUp, current > 1 - Self.sameLevel { return Step(level: 1, limit: .upper) }
        if !isUp, current < Self.sameLevel { return Step(level: 0, limit: .lower) }

        // The same rule as in macOS: first to the nearest fine step, then a whole step from there
        let start = (current * Self.fineSteps).rounded() / Self.fineSteps
        let steps = isFine ? Self.fineSteps : Self.steps
        let level = (((start * steps) + (isUp ? 1 : -1)).rounded(.down) / steps).clamped(to: 0...1)
        if isObeyed {
            last = Request(level: level, isUp: isUp, distance: isFine ? 1 : Self.fineSteps / Self.steps, time: time, before: reading)
        }
        return Step(level: level)
    }

    /// - Parameter reading: what the device says right after the request, or nothing if it reported an error.
    public mutating func answered(_ reading: Double?) {
        guard let reading else { return giveUp() }
        last?.answer = Self.clean(reading)
    }

    /// The device reports a level by itself. A slow one corrects its first answer that way,
    /// and anything else means that somebody moved the level and the last request is history.
    public mutating func noticed(_ reading: Double, at time: Double) {
        let reading = Self.clean(reading)
        guard let last, let answer = last.answer, abs(reading - answer) >= Self.sameLevel else { return }
        let isSettled = time - last.time >= Self.settleTime
        if abs(reading - last.level) <= (isSettled ? Self.lateAnswer : 1 / Self.steps) {
            self.last?.answer = reading
        } else if isSettled {
            self.last = nil
        } else {
            self.last?.answer = nil
        }
    }

    /// Another device deserves a new chance.
    public mutating func forget() { self = LevelKeeper() }

    /// Many devices round to steps of their own. As long as nobody else moves the level, what we asked for
    /// is the better number: it keeps a coarse device from getting stuck and the bar from trembling.
    public func level(for reading: Double, at time: Double) -> Double {
        let reading = Self.clean(reading)
        guard let last else { return reading }
        let isAnswer = last.answer.map { abs(reading - $0) < Self.sameLevel } ?? false
        // A wireless device may need a moment, and then the first answer was still the old one
        let isLateAnswer = abs(reading - last.level) <= Self.lateAnswer
        return isAnswer || isLateAnswer || time - last.time < Self.settleTime ? last.level : reading
    }

    private mutating func countMisses(isUp: Bool, reading: Double, at time: Double) {
        guard let last, last.isUp == isUp, abs(reading - last.before) < Self.sameLevel else { return missed = 0 }
        // The device has not even answered yet
        guard last.answer != nil else { return }
        // Close to the end there is nothing left to follow
        let isAtTheEnd = last.level == 0 || last.level == 1
        guard !isAtTheEnd || abs(reading - last.level) > 1 / Self.steps else { return }
        if missed == 0 { firstMiss = last.time }
        missed += last.distance
        if missed >= Self.patience, time - firstMiss >= Self.patienceTime { giveUp() }
    }

    /// What was asked for last is not worth remembering: it never became true.
    private mutating func giveUp() {
        isObeyed = false
        last = nil
    }

    private static func clean(_ reading: Double) -> Double {
        reading.isFinite ? reading.clamped(to: 0...1) : 0
    }
}
