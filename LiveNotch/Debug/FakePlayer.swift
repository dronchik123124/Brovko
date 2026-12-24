#if DEBUG
import AppKit
import LiveNotchCore
import UniformTypeIdentifiers

/// A made-up player for filming the island without anybody's music. Run the app with "-fakePlayer YES"
/// and send "player play", "player next", "player late" and so on, see `run`.
/// A click on the cover opens the app from "-fakePlayerApp bundle.id".
@MainActor
final class FakePlayer: MediaSource {
    var changed: (NowPlaying?) -> Void = { _ in }

    private struct Song {
        var title: String
        var artist: String
        var colors: [NSColor]
        var symbol: String
        var length: Double?
    }

    private static let songs = [
        Song(title: "Morning Light", artist: "The Sample Band", colors: [.systemOrange, .systemPink], symbol: "sun.max.fill", length: 214),
        Song(title: "A Very Long Title That Will Never Fit Into the Card of an Island", artist: "Somebody and the Others With a Long Name of Their Own", colors: [.systemTeal, .systemBlue], symbol: "water.waves", length: 3905),
        Song(title: "Paper Boats", artist: "Nobody", colors: [.systemGreen, .systemMint], symbol: "leaf.fill", length: 95),
        Song(title: "Live Radio", artist: "", colors: [.darkGray, .black], symbol: "radio.fill", length: nil),
    ]

    private static let everything: Set<MediaCommand> = [.togglePlayPause, .next, .previous, .seek, .changeShuffle, .changeRepeat]

    private var index = 0
    private var now: NowPlaying?
    private var isOn = false

    func start() {
        isOn = true
        changed(now)
    }

    func stop() { isOn = false }

    func perform(_ order: MediaOrder) {
        Log.media.notice("Fake player: \(order.arguments.joined(separator: " "), privacy: .public)")
        // A real player answers a moment later too
        Task {
            try? await Task.sleep(for: .milliseconds(120))
            switch order {
            case .command(.togglePlayPause): turn(on: now?.isPlaying != true)
            case .command(.play): turn(on: true)
            case .command(.pause): turn(on: false)
            case .command(.next): change(to: index + 1)
            case .command(.previous): change(to: index + Self.songs.count - 1)
            case .command(.seek), .command(.changeRepeat), .command(.changeShuffle): break
            case .seek(let seconds): tell { $0.position = PlayPosition(seconds: seconds, time: Self.time) }
            case .shuffle(let mode): tell { $0.shuffle = mode }
            case .repeats(let mode): tell { $0.repeats = mode }
            }
        }
    }

    func run(_ word: String, number: Double?) {
        switch word {
        case "play": now == nil ? change(to: Int(number ?? 0)) : turn(on: true)
        case "pause": turn(on: false)
        case "next": change(to: number.map(Int.init) ?? index + 1)
        // The title first and the cover later, the way real players do it
        case "late": change(to: index + 1, coverAfter: number ?? 0.4)
        // The next title with the cover of the last one, the way YouTube does it
        case "stale": change(to: index + 1, coverAfter: number ?? 0.6, meanwhile: now?.artwork)
        case "bare": change(to: index + 1, coverAfter: .infinity)
        case "seek": tell { $0.position = PlayPosition(seconds: number ?? 0, time: Self.time) }
        case "browser": tell { $0.commands = [.play, .pause, .seek] }
        case "quit": now = nil; report()
        // Between two songs many players say for a moment that nothing plays
        case "gap":
            changed(nil)
            Task {
                try? await Task.sleep(for: .seconds(number ?? 0.5))
                change(to: index + 1)
            }
        default: Log.media.error("Unknown player command")
        }
    }

    private static var time: Double { Date.now.timeIntervalSince1970 }

    private func change(to index: Int, coverAfter delay: Double = 0, meanwhile old: NowPlaying.Artwork? = nil) {
        self.index = index % Self.songs.count
        let song = Self.songs[self.index]
        var next = NowPlaying(app: UserDefaults.standard.string(forKey: "fakePlayerApp") ?? "com.apple.Music", title: song.title)
        next.artist = song.artist
        next.duration = song.length
        next.position = PlayPosition(seconds: 0, time: Self.time)
        next.isPlaying = true
        next.shuffle = now?.shuffle ?? .off
        next.repeats = now?.repeats ?? .off
        next.commands = song.length == nil ? [.togglePlayPause] : Self.everything
        let cover = Self.cover(song)
        next.artwork = delay == 0 ? cover : old
        now = next
        report()
        guard delay > 0, delay.isFinite else { return }
        Task {
            try? await Task.sleep(for: .seconds(delay))
            tell { $0.artwork = cover }
        }
    }

    private func turn(on isPlaying: Bool) {
        tell {
            $0.position = $0.seconds(at: Self.time).map { PlayPosition(seconds: $0, time: Self.time) }
            $0.isPlaying = isPlaying
        }
    }

    private func tell(_ change: (inout NowPlaying) -> Void) {
        guard var next = now else { return }
        change(&next)
        now = next
        report()
    }

    private func report() { if isOn { changed(now) } }

    private static func cover(_ song: Song) -> NowPlaying.Artwork {
        let picture = NSImage(size: NSSize(width: 480, height: 270), flipped: false) { rect in
            NSGradient(colors: song.colors)?.draw(in: rect, angle: -60)
            let look = NSImage.SymbolConfiguration(pointSize: 120, weight: .bold).applying(.init(paletteColors: [.white]))
            guard let symbol = NSImage(systemSymbolName: song.symbol, accessibilityDescription: nil)?.withSymbolConfiguration(look) else { return true }
            symbol.draw(in: NSRect(x: rect.midX - symbol.size.width / 2, y: rect.midY - symbol.size.height / 2, width: symbol.size.width, height: symbol.size.height))
            return true
        }
        return NowPlaying.Artwork(picture.tiffRepresentation ?? Data())
    }
}
#endif
