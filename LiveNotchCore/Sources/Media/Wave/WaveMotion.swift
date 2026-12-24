import Foundation

/// Every number that shapes the movement of the wave. Belongs next to `Motion`.
public struct WaveMotion: Equatable, Sendable {
    public var reduceMotion: Bool

    public init(reduceMotion: Bool = false) { self.reduceMotion = reduceMotion }

    /// From wherever the bars are into the tune.
    public var rise: Double { reduceMotion ? 0.2 : 0.32 }
    /// Down to dots. Slower than the rise: the music lets go, it is not cut off.
    public var fall: Double { reduceMotion ? 0.2 : 0.55 }
    /// Each next bar starts to fall a little later.
    public var stagger: Double { reduceMotion ? 0 : 0.035 }
    public var recolor: Double { 0.4 }

    /// The bars are tiny, and more frames than this only keep the window server busy.
    public static let frameRate: Float = 30

    /// What stands in for the tune when the person asked for less motion.
    public static let still = [0.45, 0.85, 0.6, 1, 0.5]
}
