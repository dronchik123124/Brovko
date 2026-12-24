import Foundation

/// The players that can be asked and told directly when the adapter does not work.
public enum ScriptedPlayer: String, CaseIterable, Sendable {
    case music = "com.apple.Music"
    case spotify = "com.spotify.client"

    /// The name of the message the player sends to everybody when something changes.
    public var notification: String {
        switch self {
        case .music: "com.apple.Music.playerInfo"
        case .spotify: "com.spotify.client.PlaybackStateChanged"
        }
    }

    /// What the scripting dictionary of the player can do. Nobody asks it, so it never changes.
    public var commands: Set<MediaCommand> {
        [.togglePlayPause, .next, .previous, .seek, .changeShuffle, .changeRepeat]
    }
}

/// What a player tells everybody. It needs no permission to hear, but the format is documented nowhere,
/// so any part of it may be missing.
public struct PlayerNews: Equatable, Sendable {
    public var player: ScriptedPlayer
    public var isPlaying: Bool
    /// Nothing when only the state came. Music does that shortly before every new song, so it is not the end.
    public var nowPlaying: NowPlaying?
    /// "spotify:track:..." in Spotify.
    public var identifier: String?

    /// - Parameter time: seconds since 1970.
    public init?(from player: ScriptedPlayer, _ info: [String: Any], at time: Double) {
        guard let state = info["Player State"] as? String, ["Playing", "Paused", "Stopped"].contains(state) else { return nil }
        self.player = player
        isPlaying = state == "Playing"
        guard let title = info["Name"] as? String, !title.isEmpty else { return }

        var now = NowPlaying(app: player.rawValue, title: title)
        now.artist = info["Artist"] as? String ?? ""
        now.album = info["Album"] as? String ?? ""
        now.isPlaying = isPlaying
        now.commands = player.commands
        // Both count the length in milliseconds, but the position in seconds
        let length = (info[player == .music ? "Total Time" : "Duration"] as? NSNumber)?.doubleValue ?? 0
        now.duration = length > 0 ? length / 1000 : nil
        if player == .spotify {
            identifier = info["Track ID"] as? String
            now.position = (info["Playback Position"] as? NSNumber).map { PlayPosition(seconds: $0.doubleValue, time: time) }
        }
        nowPlaying = now
    }
}

/// Makes a link that can be sent to somebody.
public enum MediaLink {
    /// "spotify:track:ID" becomes "https://open.spotify.com/track/ID". A local file and an advertisement have no page.
    public static func spotify(_ identifier: String) -> URL? {
        let parts = identifier.split(separator: ":", omittingEmptySubsequences: false)
        guard
            parts.count == 3, parts[0] == "spotify", ["track", "episode"].contains(parts[1]),
            parts[2].count == 22, parts[2].allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) })
        else { return nil }
        return URL(string: "https://open.spotify.com/\(parts[1])/\(parts[2])")
    }
}
