/// Decides what of all the news from the players is worth showing, and for how long.
///
/// Between two songs the players often say that nothing plays at all, and the cover comes later than the title.
/// Shown as it is, that would make the island blink with every song.
public struct MediaSession: Equatable, Sendable {
    public enum Event: Equatable, Sendable {
        case started
        /// Comes once for each track, and only while it really plays.
        case newTrack
        case ended
    }

    /// How long nothing may play before it counts as the end.
    static let gap = 1.2
    /// How long the old cover stays when the new one is late.
    static let coverPatience = 2.0
    public static let idleRange: ClosedRange<Double> = 2...120

    /// Seconds a paused track stays in the island.
    public var idleDuration = 10.0
    public private(set) var shown: NowPlaying?
    public private(set) var isActive = false

    /// The player took its track away, and only the wait for the next one keeps it on screen.
    private var isGone = false
    private var hidesAt: Double?
    private var dropsCoverAt: Double?
    private var announced: NowPlaying.Track?

    public init() {}

    /// When to call `check` next. Nothing has to be asked before that.
    public var nextCheck: Double? { [hidesAt, dropsCoverAt].compactMap(\.self).min() }

    public mutating func receive(_ now: NowPlaying?, at time: Double) -> [Event] {
        guard var now else {
            guard shown != nil else { return [] }
            isGone = true
            dropsCoverAt = nil
            hidesAt = min(hidesAt ?? .infinity, time + Self.gap)
            return []
        }
        if now.artwork != nil {
            dropsCoverAt = nil
        } else if let old = shown?.artwork {
            now.artwork = old
            // The same track never loses its cover, whatever the player says
            if now.track != shown?.track, dropsCoverAt == nil { dropsCoverAt = time + Self.coverPatience }
        }
        let wasPlaying = shown?.isPlaying == true || isGone
        isGone = false
        shown = now

        guard now.isPlaying else {
            // Every small change of a paused track would otherwise keep it here for longer
            if isActive, wasPlaying || hidesAt == nil { hidesAt = time + idleDuration }
            return []
        }
        hidesAt = nil
        var events: [Event] = []
        if !isActive {
            isActive = true
            events.append(.started)
        }
        if announced != now.track, !now.isAdvertisement {
            announced = now.track
            events.append(.newTrack)
        }
        return events
    }

    public mutating func check(at time: Double) -> [Event] {
        if let dropsCoverAt, time >= dropsCoverAt {
            self.dropsCoverAt = nil
            shown?.artwork = nil
        }
        guard let hidesAt, time >= hidesAt else { return [] }
        self.hidesAt = nil
        // A paused track is still there and comes back with its cover when it goes on
        if isGone { shown = nil }
        guard isActive else { return [] }
        isActive = false
        return [.ended]
    }
}
