import Foundation

/// The numbers are the ones of MediaRemote.
public enum MediaCommand: Int, CaseIterable, Sendable {
    case play = 0
    case pause = 1
    case togglePlayPause = 2
    case next = 4
    case previous = 5
    case seek = 24
    case changeRepeat = 25
    case changeShuffle = 26
}

/// What some app plays, as far as it tells.
public struct NowPlaying: Equatable, Sendable {
    public enum Shuffle: Int, Sendable {
        case off = 1
        case albums
        case tracks
    }

    public enum Repeat: Int, Sendable {
        case off = 1
        case track
        case playlist
    }

    /// The encoded picture. Two of them are compared by a number, because the bytes can be megabytes.
    public struct Artwork: Equatable, Sendable {
        public let data: Data
        public let id: Int

        public init(_ data: Data) {
            self.data = data
            var hasher = Hasher()
            data.withUnsafeBytes { hasher.combine(bytes: $0) }
            id = hasher.finalize()
        }

        public static func == (one: Artwork, other: Artwork) -> Bool { one.id == other.id }
    }

    /// Tells one track from another. The players have no number that stays the same for one song.
    public struct Track: Hashable, Sendable {
        public var app: String
        public var title: String
        public var artist: String
    }

    /// The app a person knows, which for Safari is not the process that plays.
    public var app: String
    /// The process that plays, if it is known.
    public var process: Int32?
    public var title: String
    public var artist = ""
    public var album = ""
    /// Seconds. A live stream has none.
    public var duration: Double?
    public var position: PlayPosition?
    public var isPlaying = false
    public var isAdvertisement = false
    public var shuffle: Shuffle?
    public var repeats: Repeat?
    /// Nothing when the app did not say what it can do.
    public var commands: Set<MediaCommand>?
    public var artwork: Artwork?

    public init(app: String, title: String) {
        self.app = app
        self.title = title
    }

    public var track: Track { Track(app: app, title: title, artist: artist) }

    public func can(_ command: MediaCommand) -> Bool {
        guard let commands else { return [.togglePlayPause, .next, .previous].contains(command) }
        return commands.contains(command)
    }

    /// Browsers know only the two separate commands.
    public var playPauseCommand: MediaCommand? {
        let candidates: [MediaCommand] = [.togglePlayPause, isPlaying ? .pause : .play]
        return candidates.first(where: can)
    }

    /// The slider makes sense only when there is an end and a way to get there.
    public var hasSlider: Bool { (duration ?? 0) > 0 && position != nil }

    /// - Parameter time: seconds since 1970.
    public func seconds(at time: Double) -> Double? {
        guard let position else { return nil }
        let seconds = isPlaying ? position.seconds(at: time) : position.seconds
        return max(0, duration.map { min(seconds, $0) } ?? seconds)
    }
}

/// Where the track was at one moment. Everything after that is counted, not asked.
public struct PlayPosition: Equatable, Sendable {
    public var seconds: Double
    /// Seconds since 1970.
    public var time: Double
    public var rate: Double

    public init(seconds: Double, time: Double, rate: Double = 1) {
        self.seconds = seconds
        self.time = time
        self.rate = rate
    }

    public func seconds(at now: Double) -> Double { seconds + max(0, now - time) * rate }
}
