/// Notices that the adapter runs and hears nothing: a player says that it plays, and the adapter does not know about it.
/// That happens when macOS stops telling perl what plays, and nothing else shows it.
public struct AdapterDoubt: Equatable, Sendable {
    /// The adapter hears about a track in a fraction of a second.
    static let patience = 5.0

    private var isSilent = true
    private var since: Double?

    public init() {}

    /// When `isDeaf` may become true.
    public var nextCheck: Double? { since.map { $0 + Self.patience } }

    public mutating func adapterSaid(_ now: NowPlaying?) {
        isSilent = now == nil
        if !isSilent { since = nil }
    }

    public mutating func playerSaid(isPlaying: Bool, at time: Double) {
        if !isPlaying {
            since = nil
        } else if isSilent, since == nil {
            since = time
        }
    }

    public func isDeaf(at time: Double) -> Bool { nextCheck.map { time >= $0 } ?? false }
}
