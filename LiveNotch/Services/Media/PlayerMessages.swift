import LiveNotchCore
import Foundation

/// Hears what Music and Spotify tell everybody when a track changes. It needs no permission.
@MainActor
final class PlayerMessages: NSObject {
    var heard: [(PlayerNews) -> Void] = []
    /// Spotify names its track only here, and the link to it is made of that.
    private(set) var latest: [ScriptedPlayer: PlayerNews] = [:]

    #if DEBUG
    /// "-playerMessages prefix" listens to made-up messages, which no other app can take for real ones.
    private static let prefix = UserDefaults.standard.string(forKey: "playerMessages") ?? ""
    #else
    private static let prefix = ""
    #endif

    override init() {
        super.init()
        for player in ScriptedPlayer.allCases {
            // Otherwise macOS keeps the messages back while the app is in the background, and that is always
            DistributedNotificationCenter.default().addObserver(
                self, selector: #selector(hear), name: Notification.Name(Self.prefix + player.notification), object: nil,
                suspensionBehavior: .deliverImmediately
            )
        }
    }

    @objc private func hear(_ notification: Notification) {
        guard let player = ScriptedPlayer.allCases.first(where: { Self.prefix + $0.notification == notification.name.rawValue }) else { return }
        let info = Dictionary(uniqueKeysWithValues: (notification.userInfo ?? [:]).compactMap { key, value in (key as? String).map { ($0, value) } })
        guard let news = PlayerNews(from: player, info, at: Date.now.timeIntervalSince1970) else { return }
        latest[player] = news
        for hear in heard { hear(news) }
    }
}
