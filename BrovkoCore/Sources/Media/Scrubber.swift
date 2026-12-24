/// The place in the track that the slider shows while a person moves it and right after.
///
/// The player answers a jump a moment later. Until then the slider stays where it was let go
/// instead of flying back to the old place.
public struct Scrubber: Equatable, Sendable {
    /// How long a player may take before the jump counts as refused.
    public static let patience = 2.0
    /// Players land near the place they were asked for, not exactly on it.
    static let tolerance = 1.5

    private struct Held: Equatable {
        var seconds: Double
        var track: NowPlaying.Track
    }

    private struct Jump: Equatable {
        var target: PlayPosition
        var old: PlayPosition?
        var track: NowPlaying.Track
    }

    private var held: Held?
    private var jump: Jump?
    /// The track changed under the finger. Where the finger goes from there was not meant for the new one.
    private var isLost = false

    public init() {}

    public var isHeld: Bool { held != nil }

    public mutating func drag(to seconds: Double, on now: NowPlaying) {
        if !isLost { held = Held(seconds: seconds, track: now.track) }
    }

    public mutating func cancel() {
        held = nil
        isLost = false
    }

    /// - Parameter time: seconds since 1970.
    /// - Returns: where the player should go.
    public mutating func drop(on now: NowPlaying, at time: Double) -> Double? {
        let seconds = held?.seconds
        cancel()
        guard let seconds else { return nil }
        let rate = now.isPlaying ? now.position?.rate ?? 1 : 0
        jump = Jump(target: PlayPosition(seconds: seconds, time: time, rate: rate), old: now.position, track: now.track)
        return seconds
    }

    /// Call it with all the news from the player.
    public mutating func follow(_ now: NowPlaying?, at time: Double) {
        if let held, held.track != now?.track {
            self.held = nil
            isLost = true
        }
        guard let jump else { return }
        guard let now, now.track == jump.track else {
            self.jump = nil
            return
        }
        guard now.position != jump.old, let seconds = now.seconds(at: time) else { return }
        if abs(seconds - jump.target.seconds(at: time)) < Self.tolerance { self.jump = nil }
    }

    /// A paused player has no news and would leave a refused jump on screen for good.
    public mutating func expire(at time: Double) {
        if let jump, time - jump.target.time >= Self.patience { self.jump = nil }
    }

    public func seconds(in now: NowPlaying, at time: Double) -> Double? {
        if let held { return held.seconds }
        guard let jump, time - jump.target.time < Self.patience else { return now.seconds(at: time) }
        return min(jump.target.seconds(at: time), now.duration ?? .infinity)
    }
}
