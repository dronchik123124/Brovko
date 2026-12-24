import LiveNotchCore
import CoreServices
import Foundation

/// Asks and orders one player through Apple events. Each player has a queue of its own,
/// so one that hangs holds up neither the other one nor the threads of the app.
actor PlayerScripting {
    nonisolated let player: ScriptedPlayer
    private let queue: DispatchSerialQueue
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    /// Never kept as a value: for a song from the network macOS 26 gives out a track that it does not find afterwards.
    private static var track: NSAppleEventDescriptor { Specifier.property("pTrk") }

    init(_ player: ScriptedPlayer) {
        self.player = player
        queue = DispatchSerialQueue(label: "LiveNotch.scripting.\(player.rawValue)", qos: .userInitiated)
    }

    /// Nothing when the player has no track. A single value that is missing stays empty.
    func read() throws -> NowPlaying? {
        let app = try ScriptTarget(app: player.rawValue)
        // Once more when the track changed halfway, so that a title never meets the artist of another song
        for _ in 0..<2 {
            let before = try identifier(in: app)
            let now = try readOnce(app)
            if try identifier(in: app) == before { return now }
        }
        return nil
    }

    private func readOnce(_ app: ScriptTarget) throws -> NowPlaying? {
        let state = try app.get(Specifier.property("pPlS")).enumCodeValue
        guard state != fourCC("kPSS"), let title = try text("pnam", in: app), !title.isEmpty else { return nil }
        var now = NowPlaying(app: player.rawValue, title: title)
        now.isPlaying = state != fourCC("kPSp")
        now.commands = player.commands
        now.artist = try text("pArt", in: app) ?? ""
        now.album = try text("pAlb", in: app) ?? ""
        let length = try value { try app.get(Specifier.property("pDur", of: Self.track)).doubleValue } ?? 0
        // The dictionary of Spotify promises seconds, but these are milliseconds
        now.duration = length > 0 ? (player == .spotify ? length / 1000 : length) : nil
        switch player {
        case .music:
            now.shuffle = try value { try app.get(Specifier.property("pShE")).booleanValue ? .tracks : .off }
            now.repeats = try value { NowPlaying.Repeat(code: try app.get(Specifier.property("pRpt")).enumCodeValue) }
        case .spotify:
            // The words with "enabled" share one code in its dictionary, so neither can be trusted
            now.shuffle = try value { try app.get(Specifier.property("pShu")).booleanValue ? .tracks : .off }
            now.repeats = try value { try app.get(Specifier.property("pRep")).booleanValue ? .playlist : .off }
        }
        now.position = try value { try app.get(Specifier.property("pPos")).doubleValue }
            .map { PlayPosition(seconds: $0, time: Date.now.timeIntervalSince1970) }
        return now
    }

    enum Cover {
        case data(Data)
        case address(URL)
    }

    /// Music gives the picture itself and Spotify only tells where it is.
    func cover() throws -> Cover? {
        let app = try ScriptTarget(app: player.rawValue)
        switch player {
        case .music:
            let picture = Specifier.element("cArt", 1, of: Self.track)
            return try value { try app.get(Specifier.property("pRaw", of: picture)).data }.flatMap { $0.isEmpty ? nil : .data($0) }
        case .spotify:
            return try text("aUrl", in: app).flatMap(URL.init(string:)).map(Cover.address)
        }
    }

    /// "spotify:track:..." in Spotify and a number that means nothing outside of the library in Music.
    func identifier() throws -> String? { try identifier(in: ScriptTarget(app: player.rawValue)) }

    /// The heart of a song in Music. The title makes sure that it is still the same song.
    func isFavorite(_ title: String) throws -> Bool? {
        let app = try ScriptTarget(app: player.rawValue)
        guard player == .music, try text("pnam", in: app) == title else { return nil }
        return try value { try app.get(Specifier.property("pLov", of: Self.track)).booleanValue }
    }

    func setFavorite(_ title: String, _ isFavorite: Bool) throws {
        let app = try ScriptTarget(app: player.rawValue)
        guard player == .music, try text("pnam", in: app) == title else { return }
        try app.set(Specifier.property("pLov", of: Self.track), to: NSAppleEventDescriptor(boolean: isFavorite))
    }

    func perform(_ order: MediaOrder) throws {
        let app = try ScriptTarget(app: player.rawValue)
        switch order {
        case .command(let command): try perform(command, in: app)
        case .seek(let seconds): try app.set(Specifier.property("pPos"), to: NSAppleEventDescriptor(double: max(0, seconds)))
        case .shuffle(let mode):
            let isOn = NSAppleEventDescriptor(boolean: mode != .off)
            try app.set(player == .music ? Specifier.property("pShE") : Specifier.property("pShu"), to: isOn)
        case .repeats(let mode):
            switch player {
            case .music: try app.set(Specifier.property("pRpt"), to: NSAppleEventDescriptor(enumCode: mode.code))
            // Spotify cannot repeat one track, so its button only goes on and off
            case .spotify: try app.set(Specifier.property("pRep"), to: NSAppleEventDescriptor(boolean: mode == .playlist))
            }
        }
    }

    private func perform(_ command: MediaCommand, in app: ScriptTarget) throws {
        switch (player, command) {
        case (.music, .togglePlayPause): try app.send("hook", "PlPs")
        case (.music, .next): try app.send("hook", "Next")
        // Back to the beginning first and to the song before on the second press, like the button in Music
        case (.music, .previous): try app.send("hook", "Back")
        case (.spotify, .togglePlayPause): try app.send("spfy", "PlPs")
        case (.spotify, .next): try app.send("spfy", "Next")
        case (.spotify, .previous): try app.send("spfy", "Prev")
        case (_, .play), (_, .pause), (_, .seek), (_, .changeRepeat), (_, .changeShuffle): break
        }
    }

    private func identifier(in app: ScriptTarget) throws -> String? {
        try value { try app.get(player == .music ? Specifier.property("pPIS", of: Self.track) : Specifier.property("spur", of: Self.track)).stringValue }
    }

    private func text(_ code: StaticString, in app: ScriptTarget) throws -> String? {
        try value { try app.get(Specifier.property(code, of: Self.track)).stringValue }
    }

    /// One missing value is no reason to give up, unlike a player that is closed or may not be asked.
    private func value<Value>(_ read: () throws -> Value?) throws -> Value? {
        do {
            return try read()
        } catch ScriptingError.unavailable {
            return nil
        }
    }
}

private extension NowPlaying.Repeat {
    init?(code: FourCharCode) {
        switch code {
        case fourCC("kRpO"): self = .off
        case fourCC("kRp1"): self = .track
        case fourCC("kAll"): self = .playlist
        default: return nil
        }
    }

    var code: FourCharCode {
        switch self {
        case .off: fourCC("kRpO")
        case .track: fourCC("kRp1")
        case .playlist: fourCC("kAll")
        }
    }
}
