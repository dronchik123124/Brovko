import os

/// What the audio queue tells the rest of the app.
public struct WaveSnapshot: Equatable, Sendable {
    /// Heights of the bars from 0 to 1. Only the first five are used, the type just fits into a register.
    public var levels: SIMD8<Float>
    /// How much sound has arrived altogether, silence included.
    public var heardSeconds: Double
    /// For how long every single sample has been exactly zero.
    public var silentSeconds: Double
    /// Something other than zeros has arrived at least once, so macOS does let us listen.
    public var hasHeard: Bool

    public init(levels: SIMD8<Float> = SIMD8(), heardSeconds: Double = 0, silentSeconds: Double = 0, hasHeard: Bool = false) {
        self.levels = levels
        self.heardSeconds = heardSeconds
        self.silentSeconds = silentSeconds
        self.hasHeard = hasHeard
    }
}

/// Carries the latest snapshot from the audio queue to the screen.
public final class WaveMailbox: Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: WaveSnapshot())

    public init() {}

    /// Never waits: if the screen is reading right now, the next snapshot is only ten milliseconds away.
    public func post(_ snapshot: WaveSnapshot) {
        lock.withLockIfAvailable { $0 = snapshot }
    }

    public var latest: WaveSnapshot { lock.withLock { $0 } }
}
