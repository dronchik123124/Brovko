import Foundation

/// Puts the lines of the adapter together into what is playing now.
///
/// A line either replaces everything or carries only what is different, where null takes a value away.
/// Every value is read on its own: the format is not documented, and one strange value should not cost the whole line.
public struct MediaStreamReader: Sendable {
    public private(set) var nowPlaying: NowPlaying?
    /// Before the first line nothing is known, which is not the same as nothing playing.
    public private(set) var hasRead = false

    private var texts: [String: String] = [:]
    private var numbers: [String: Double] = [:]
    private var commands: Set<MediaCommand>?
    private var artwork: NowPlaying.Artwork?
    private var position: PlayPosition?

    public init() {}

    /// - Parameter time: when the line came, in seconds since 1970.
    /// - Returns: false when it is not a line of the adapter.
    @discardableResult
    public mutating func read(_ line: Data, at time: Double) -> Bool {
        guard
            let line = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
            line["type"] as? String == "data", let payload = line["payload"] as? [String: Any]
        else { return false }
        let old = nowPlaying
        if line["diff"] as? Bool != true { self = MediaStreamReader() }
        for (key, value) in payload { set(key, value) }
        follow(payload, since: old, at: time)
        nowPlaying = assembled
        hasRead = true
        return true
    }

    private mutating func set(_ key: String, _ value: Any) {
        switch key {
        case "artworkData":
            artwork = (value as? String).flatMap { Data(base64Encoded: $0) }.flatMap { $0.isEmpty ? nil : NowPlaying.Artwork($0) }
        case "supportedCommands":
            commands = (value as? [Any]).map { list in
                Set(list.compactMap { entry in
                    guard let entry = entry as? [String: Any], entry["enabled"] as? Bool == true else { return nil }
                    return (entry["id"] as? Int).flatMap(MediaCommand.init)
                })
            }
        default:
            texts[key] = value as? String
            numbers[key] = (value as? NSNumber)?.doubleValue
        }
    }

    /// A pause comes in two lines: first only that it is paused, and a moment later where. In between
    /// the old numbers would say that the track jumped back to where it was started.
    private mutating func follow(_ payload: [String: Any], since old: NowPlaying?, at time: Double) {
        let rate = numbers["playbackRate"] ?? 1
        if payload["elapsedTimeMicros"] != nil || payload["timestampEpochMicros"] != nil || position == nil {
            position = numbers["elapsedTimeMicros"].map { elapsed in
                PlayPosition(
                    seconds: elapsed / 1_000_000, time: numbers["timestampEpochMicros"].map { $0 / 1_000_000 } ?? time, rate: rate
                )
            }
        } else if isPlaying != old?.isPlaying || rate != position?.rate, let seconds = old?.seconds(at: time) {
            position = PlayPosition(seconds: seconds, time: time, rate: rate)
        }
    }

    private var isPlaying: Bool { numbers["playing"] == 1 }

    private var assembled: NowPlaying? {
        guard let title = texts["title"], !title.isEmpty else { return nil }
        let app = texts["parentApplicationBundleIdentifier"] ?? texts["bundleIdentifier"] ?? ""
        var now = NowPlaying(app: app, title: title)
        now.process = numbers["processIdentifier"].flatMap(Int32.init(exactly:))
        now.artist = texts["artist"] ?? ""
        now.album = texts["album"] ?? ""
        now.duration = numbers["durationMicros"].flatMap { $0 > 0 ? $0 / 1_000_000 : nil }
        now.position = position
        now.isPlaying = isPlaying
        now.isAdvertisement = numbers["isAdvertisement"] == 1
        now.shuffle = numbers["shuffleMode"].flatMap(Int.init(exactly:)).flatMap(NowPlaying.Shuffle.init)
        now.repeats = numbers["repeatMode"].flatMap(Int.init(exactly:)).flatMap(NowPlaying.Repeat.init)
        now.commands = commands
        now.artwork = artwork
        return now
    }
}
