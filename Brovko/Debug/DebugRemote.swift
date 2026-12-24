#if DEBUG
import BrovkoCore
import Foundation

/// Lets a script do what the buttons of the debug panel do, so a movement can be filmed at an exact moment.
/// Send a distributed notification named "Brovko.debug" with a command as its object, for example "volume 0.6".
@MainActor
final class DebugRemote {
    private let center: IslandCenter
    private let settingsWindow: SettingsWindow
    private var observer: NSObjectProtocol?

    init(center: IslandCenter, settingsWindow: SettingsWindow) {
        self.center = center
        self.settingsWindow = settingsWindow
        observer = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("Brovko.debug"), object: nil, queue: .main
        ) { [weak self] note in
            let command = note.object as? String ?? ""
            MainActor.assumeIsolated { self?.run(command.split(separator: " ").map(String.init)) }
        }
    }

    private func run(_ words: [String]) {
        guard let name = words.first else { return }
        let word = words.dropFirst().first ?? ""
        let number = Double(word)
        switch name {
        case "volume", "brightness", "keyboardLight":
            let hud = HUD(
                kind: HUD.Kind(rawValue: name)!, level: number ?? 0.5, isMuted: words.contains("muted"),
                output: words.compactMap(SoundOutput.init(rawValue:)).first ?? .speaker,
                limit: words.contains("upper") ? .upper : words.contains("lower") ? .lower : nil
            )
            center.send(.overlay(.hud(hud), seconds: 1.5))
        case "settings": word == "close" ? settingsWindow.close() : settingsWindow.reveal(SettingsPage(rawValue: word))
        case "slowdown": IslandClock.shared.slowdown = number ?? 1
        case "start": ActivityKind(rawValue: word).map { center.send(.activityStarted($0)) }
        case "end": ActivityKind(rawValue: word).map { center.send(.activityEnded($0)) }
        case "click": center.send(.clicked)
        case "close": center.send(.clickedOutside)
        case "peek": center.send(.overlay(.peek(.nowPlaying), seconds: number ?? 2))
        case "swipe": SwipeDirection(rawValue: word).map { center.send(.swiped($0)) }
        case "ask": center.send(.attentionRequested)
        case "answer": center.send(.attentionResolved)
        default: Log.app.error("Unknown debug command: \(name, privacy: .public)")
        }
    }
}
#endif
