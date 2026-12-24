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
    /// How long the old cover stays when the new one is late, and how long a new one may replace it with a turn.
    static let coverPatience = 2.0

    /// Seconds a paused track stays in the island.
    public var idleDuration = MusicSettings().idleDuration
    public private(set) var shown: NowPlaying?
    public private(set) var isActive = false
    /// The player itself is in front and says the same things already.
    public private(set) var isCovered = false
    /// Goes up each time another track brings its cover, so the picture knows when to turn over.
    /// A better copy of the same cover only replaces the old one.
    public private(set) var coverTurns = 0

    /// The player took its track away, and only the wait for the next one keeps it on screen.
    private var isGone = false
    private var hidesAt: Double?
    private var dropsCoverAt: Double?
    private var announced: NowPlaying.Track?
    /// The track has changed and the cover on screen is still the old one.
    private var isCoverDue = false
    /// Browsers name the next video and still send the picture of the last one, so the turn waits for another picture.
    private var stopsWaitingAt: Double?
    /// The album of the cover on screen. Its next song really has the same picture.
    private var coverAlbum = ""
    /// The cover on screen belongs to an earlier track, and this one has not brought its own yet.
    private var isCoverBorrowed = false

    public init() {}

    /// When to call `check` next. Nothing has to be asked before that.
    public var nextCheck: Double? { [hidesAt, dropsCoverAt, stopsWaitingAt].compactMap(\.self).min() }

    /// Everything goes on behind the window of the player, only nobody is told about it.
    public mutating func cover(_ isCovered: Bool) -> [Event] {
        guard isCovered != self.isCovered else { return [] }
        self.isCovered = isCovered
        guard isActive else { return [] }
        return [isCovered ? .ended : .started]
    }

    public mutating func receive(_ now: NowPlaying?, at time: Double) -> [Event] {
        let events = follow(now, at: time)
        return isCovered ? [] : events
    }

    private mutating func follow(_ now: NowPlaying?, at time: Double) -> [Event] {
        guard var now else {
            guard shown != nil else { return [] }
            isGone = true
            dropsCoverAt = nil
            hidesAt = min(hidesAt ?? .infinity, time + Self.gap)
            return []
        }
        if isActive, let shown, now.track != shown.track {
            if !isCoverDue { coverAlbum = shown.album }
            isCoverDue = true
            stopsWaitingAt = nil
        }
        if let artwork = now.artwork {
            dropsCoverAt = nil
            isCoverBorrowed = false
            if artwork != shown?.artwork || (!now.album.isEmpty && now.album == coverAlbum) {
                turnCover()
            } else if isCoverDue, stopsWaitingAt == nil {
                stopsWaitingAt = time + Self.coverPatience
            }
        } else if let old = shown?.artwork {
            now.artwork = old
            // The same track never loses its cover, whatever the player says
            if now.track != shown?.track { isCoverBorrowed = true }
            if isCoverBorrowed, dropsCoverAt == nil { dropsCoverAt = time + Self.coverPatience }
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

    /// - Parameter isWatched: the open card shows the track. A pause does not take it away from there,
    ///   or the button to go on would vanish under the pointer.
    public mutating func check(at time: Double, isWatched: Bool = false) -> [Event] {
        if let dropsCoverAt, time >= dropsCoverAt {
            self.dropsCoverAt = nil
            shown?.artwork = nil
            isCoverBorrowed = false
            turnCover()
        }
        if let stopsWaitingAt, time >= stopsWaitingAt {
            // The same video under another name: nothing new to turn to
            self.stopsWaitingAt = nil
            isCoverDue = false
        }
        guard let hidesAt, time >= hidesAt else { return [] }
        if isWatched, !isGone {
            self.hidesAt = time + idleDuration
            return []
        }
        self.hidesAt = nil
        // A paused track is still there and comes back with its cover when it goes on
        if isGone {
            shown = nil
            isCoverBorrowed = false
        }
        guard isActive else { return [] }
        isActive = false
        isCoverDue = false
        stopsWaitingAt = nil
        return isCovered ? [] : [.ended]
    }

    private mutating func turnCover() {
        guard isCoverDue else { return }
        isCoverDue = false
        stopsWaitingAt = nil
        coverTurns += 1
    }
}
