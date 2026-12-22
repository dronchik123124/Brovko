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
        var time: Double
        /// What the device said before the request and right after it.
        var before: Double
        var answer: Double?
    }

    static let steps = 16.0
    static let fineSteps = 64.0
    /// One press without an effect proves nothing: a device with four real levels ignores three presses in a row.
    static let patience = 4
    /// A held key repeats faster than a wireless device can answer.
    static let patienceTime = 1.0
    /// Some devices get to the new level gradually, and until then their answer means nothing.
    static let settleTime = 0.4

    private var last: Request?
    private var misses = 0
    private var firstMiss = 0.0
    /// False once the device failed to follow. The keys belong to macOS again until `forget`.
    public private(set) var isObeyed = true

    public init() {}

    public mutating func press(up isUp: Bool, isFine: Bool, reading: Double, at time: Double) -> Step {
        let reading = Self.clean(reading)
        countMisses(isUp: isUp, reading: reading, at: time)
        // The same rule as in macOS: first to the nearest fine step, then a whole step from there
        let start = (level(for: reading, at: time) * Self.fineSteps).rounded() / Self.fineSteps
        if start == 1, isUp { return Step(level: 1, limit: .upper) }
        if start == 0, !isUp { return Step(level: 0, limit: .lower) }

        let steps = isFine ? Self.fineSteps : Self.steps
        let level = (((start * steps) + (isUp ? 1 : -1)).rounded(.down) / steps).clamped(to: 0...1)
        last = Request(level: level, isUp: isUp, time: time, before: reading)
        return Step(level: level)
    }

    /// - Parameter reading: what the device says right after the request, or nothing if it reported an error.
    public mutating func answered(_ reading: Double?) {
        guard let reading else { return isObeyed = false }
        last?.answer = Self.clean(reading)
    }

    /// Another device deserves a new chance.
    public mutating func forget() { self = LevelKeeper() }

    /// Many devices round to steps of their own. As long as nobody else moves the level, what we asked for
    /// is the better number: it keeps a coarse device from getting stuck and the bar from trembling.
    public func level(for reading: Double, at time: Double) -> Double {
        let reading = Self.clean(reading)
        guard let last else { return reading }
        let isAnswer = last.answer.map { abs(reading - $0) < 1e-4 } ?? false
        // A wireless device may need a moment, and then the first answer was still the old one
        let isLateAnswer = abs(reading - last.level) <= 0.5 / Self.fineSteps
        return isAnswer || isLateAnswer || time - last.time < Self.settleTime ? last.level : reading
    }

    private mutating func countMisses(isUp: Bool, reading: Double, at time: Double) {
        guard let last, last.isUp == isUp, abs(reading - last.before) < 1e-4 else { return misses = 0 }
        // At the ends there is nothing to follow
        guard last.level > 0, last.level < 1 else { return }
        if misses == 0 { firstMiss = last.time }
        misses += 1
        if misses >= Self.patience, time - firstMiss >= Self.patienceTime { isObeyed = false }
    }

    private static func clean(_ reading: Double) -> Double {
        reading.isFinite ? reading.clamped(to: 0...1) : 0
    }
}
