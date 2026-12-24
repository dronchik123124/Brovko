/// Something a player is asked to do.
public enum MediaOrder: Equatable, Sendable {
    case command(MediaCommand)
    /// Seconds from the start of the track.
    case seek(Double)
    case shuffle(NowPlaying.Shuffle)
    case repeats(NowPlaying.Repeat)

    /// The words of the adapter for it. A plain "send 24" would jump nowhere, because it carries no place.
    public var arguments: [String] {
        switch self {
        case .command(let command): ["send", String(command.rawValue)]
        case .seek(let seconds): ["seek", String(Int((max(0, seconds) * 1_000_000).rounded()))]
        case .shuffle(let mode): ["shuffle", String(mode.rawValue)]
        case .repeats(let mode): ["repeat", String(mode.rawValue)]
        }
    }
}

extension NowPlaying {
    /// What to ask for when the button of this command is pressed. Nothing when the player cannot do it.
    public func order(_ command: MediaCommand) -> MediaOrder? {
        guard can(command) else { return nil }
        switch command {
        case .play, .pause, .togglePlayPause, .next, .previous: return .command(command)
        case .seek: return nil
        case .changeShuffle: return .shuffle((shuffle ?? .off) == .off ? .tracks : .off)
        case .changeRepeat:
            return switch repeats ?? .off {
            case .off: .repeats(.playlist)
            case .playlist: .repeats(.track)
            case .track: .repeats(.off)
            }
        }
    }

    /// The button next to the usual three. When the player knows nothing of the wanted one, another takes its place.
    public func extraButton(_ wanted: ExtraButton) -> ExtraButton? { [wanted, .shuffle, .repeats].first(where: has) }

    private func has(_ button: ExtraButton) -> Bool {
        switch button {
        case .shuffle: can(.changeShuffle)
        case .repeats: can(.changeRepeat)
        case .favorite: app == ScriptedPlayer.music.rawValue
        case .copyLink: app == ScriptedPlayer.spotify.rawValue || ScriptedBrowser(app: app) != nil
        }
    }

    public var skips: Set<IslandEffect.Skip> {
        var skips: Set<IslandEffect.Skip> = []
        if can(.next) { skips.insert(.next) }
        if can(.previous) { skips.insert(.previous) }
        return skips
    }
}
