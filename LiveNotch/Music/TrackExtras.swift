import LiveNotchCore
import Foundation

/// What the media system of macOS does not offer: the star of a song in Music and a link to what plays.
/// Both are asked of the player itself, so the first click may bring up the question about the permission.
@MainActor
final class TrackExtras {
    private let automation: Automation
    private let messages: PlayerMessages
    private let music = PlayerScripting(.music)
    private let spotify = PlayerScripting(.spotify)

    init(automation: Automation, messages: PlayerMessages) {
        self.automation = automation
        self.messages = messages
    }

    /// Nothing when it is not known. This never asks for the permission.
    func isFavorite(_ now: NowPlaying) async -> Bool? {
        guard now.app == music.player.rawValue, await automation.check(now.app) == .allowed else { return nil }
        return try? await music.isFavorite(now.title)
    }

    /// - Returns: what the song is after that, as Music sees it.
    func setFavorite(_ now: NowPlaying, _ isFavorite: Bool) async -> Bool? {
        guard now.app == music.player.rawValue, await automation.ask(now.app) == .allowed else { return nil }
        do {
            try await music.setFavorite(now.title, isFavorite)
            return try await music.isFavorite(now.title)
        } catch {
            Log.media.notice("Music did not take the star: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    func link(to now: NowPlaying) async -> URL? {
        if now.app == spotify.player.rawValue {
            // Spotify has told everybody the number of the track, and no permission is needed for that
            if let news = messages.latest[.spotify], news.nowPlaying?.track == now.track, let link = news.identifier.flatMap(MediaLink.spotify) {
                return link
            }
            guard await automation.ask(now.app) == .allowed else { return nil }
            return (try? await spotify.identifier()).flatMap(MediaLink.spotify)
        }
        guard await automation.ask(now.app) == .allowed else { return nil }
        return try? await BrowserScripting.address(of: now.title, in: now.app)
    }
}
