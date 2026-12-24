/// Puts together what Music and Spotify tell everybody and what they answer when they are asked.
public struct ScriptedPlayers: Equatable, Sendable {
    /// Spotify shuffles at once, but goes on telling the old state for up to a second and a half.
    public static let slowReaction = 2.5

    /// What a player was told to do. Until it has had its time, its own answer may be an old one.
    private struct Told<Mode: Equatable & Sendable>: Equatable, Sendable {
        var mode: Mode
        var until: Double
    }

    /// The players that may not be controlled. Buttons that do nothing would only be confusing.
    public var refused: Set<ScriptedPlayer> = []

    private var known: [ScriptedPlayer: NowPlaying] = [:]
    /// The one that began to play last.
    private var current: ScriptedPlayer?
    private var toldShuffle: [ScriptedPlayer: Told<NowPlaying.Shuffle>] = [:]
    private var toldRepeat: [ScriptedPlayer: Told<NowPlaying.Repeat>] = [:]

    public init() {}

    public var nowPlaying: NowPlaying? {
        guard let current, var now = known[current] else { return nil }
        if refused.contains(current) { now.commands = [] }
        return now
    }

    public func track(of player: ScriptedPlayer) -> NowPlaying.Track? { known[player]?.track }

    /// - Parameter time: seconds since 1970, here and below.
    public mutating func hear(_ news: PlayerNews, at time: Double) {
        let old = known[news.player]
        guard var now = news.nowPlaying else {
            // Only the state came. Without a song it plays on, and a stop means that nobody knows what comes next
            return follow(news.player, news.isPlaying ? old?.turned(on: true, at: time) : nil)
        }
        if let old, old.track == now.track {
            now.artwork = old.artwork
            now.shuffle = old.shuffle
            now.repeats = old.repeats
            if now.position == nil { now.position = old.turned(on: now.isPlaying, at: time).position }
        }
        follow(news.player, now)
    }

    /// - Parameter answer: what the player said when it was asked, or nothing when it has no track.
    public mutating func learn(_ answer: NowPlaying?, from player: ScriptedPlayer, at time: Double) {
        var now = answer
        if let old = known[player], old.track == now?.track { now?.artwork = old.artwork }
        if let told = toldShuffle[player], time < told.until, now?.shuffle != nil { now?.shuffle = told.mode }
        if let told = toldRepeat[player], time < told.until, now?.repeats != nil { now?.repeats = told.mode }
        follow(player, now)
    }

    /// The cover is asked for separately and may come when its song is over.
    public mutating func learn(_ cover: NowPlaying.Artwork, of track: NowPlaying.Track, from player: ScriptedPlayer) {
        if known[player]?.track == track { known[player]?.artwork = cover }
    }

    /// The player took an order. Its own answer about shuffle and repeat lags behind, and a second press
    /// before that would ask for the same thing again.
    public mutating func took(_ order: MediaOrder, _ player: ScriptedPlayer, at time: Double) {
        let until = time + Self.slowReaction
        switch order {
        case .shuffle(let mode):
            known[player]?.shuffle = mode
            toldShuffle[player] = Told(mode: mode, until: until)
        case .repeats(let wanted):
            // Spotify cannot repeat one track and stops repeating instead
            let mode = player == .spotify && wanted == .track ? .off : wanted
            known[player]?.repeats = mode
            toldRepeat[player] = Told(mode: mode, until: until)
        case .command, .seek: break
        }
    }

    public mutating func forget(_ player: ScriptedPlayer) { follow(player, nil) }

    private mutating func follow(_ player: ScriptedPlayer, _ now: NowPlaying?) {
        let hasBegun = now?.isPlaying == true && known[player]?.isPlaying != true
        known[player] = now
        if hasBegun || current == nil {
            current = player
        } else if player == current, now?.isPlaying != true, let other = known.first(where: { $0.value.isPlaying }) {
            // A paused track of the other player stays where it is: between two songs it would show up for a moment
            current = other.key
        }
    }
}

extension NowPlaying {
    /// The same track, played or paused from this moment on.
    func turned(on isPlaying: Bool, at time: Double) -> NowPlaying {
        var now = self
        now.position = seconds(at: time).map { PlayPosition(seconds: $0, time: time) }
        now.isPlaying = isPlaying
        return now
    }
}
