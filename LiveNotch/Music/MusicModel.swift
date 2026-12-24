import LiveNotchCore
import Foundation
import Observation

/// What the island shows about the music. All screens share it.
@MainActor
@Observable
final class MusicModel {
    struct Face: Equatable {
        var cover: Cover?
        /// A new number means that the cover turns over, the same one that the picture only got better.
        var turns = 0
    }

    enum Copying {
        case done
        case failed
    }

    var now: NowPlaying?
    var face = Face()
    var settings = MusicSettings()
    /// Nothing while Music has not told, for example because nobody has allowed to ask it.
    var isFavorite: Bool?
    /// How the last click on the link button ended, for the moment while the button shows it.
    private(set) var copying: Copying?
    /// The live wave is on, but only silence comes.
    var isWaveDeaf = false
    private(set) var scrubber = Scrubber()

    @ObservationIgnored var perform: (MediaOrder) -> Void = { _ in }
    @ObservationIgnored var openPlayer: () -> Void = {}
    @ObservationIgnored var setFavorite: (Bool) -> Void = { _ in }
    @ObservationIgnored var copyLink: () -> Void = {}
    /// The card has just opened.
    @ObservationIgnored var refresh: () -> Void = {}
    /// Hears the real sound for the bars, on the systems that can do it.
    @ObservationIgnored var wave: (any WaveSource)?
    @ObservationIgnored var hearAgain: () -> Void = {}
    @ObservationIgnored let outputs = OutputList()
    /// The made-up player of a demonstration must not move the real sound somewhere else.
    @ObservationIgnored var canChooseOutput = true

    private static let answerDuration = 1.6
    @ObservationIgnored private var answerEnd: Task<Void, Never>?

    var title: String { now.map { settings.cleansTitles ? TitleCleaner.clean($0.title) : $0.title } ?? "" }

    func press(_ command: MediaCommand) {
        if let order = now?.order(command) { perform(order) }
    }

    func answer(_ copying: Copying) {
        self.copying = copying
        answerEnd?.cancel()
        answerEnd = Task {
            // A second click cancels the first wait, which must not take its answer away
            guard (try? await Task.sleep(for: .seconds(Self.answerDuration))) != nil else { return }
            self.copying = nil
        }
    }

    func skip(_ skip: IslandEffect.Skip) { press(skip == .next ? .next : .previous) }

    func follow(_ now: NowPlaying?) {
        scrubber.follow(now, at: Self.time)
        if self.now != now { self.now = now }
    }

    var seconds: Double? { now.flatMap { scrubber.seconds(in: $0, at: Self.time) } }

    func drag(to seconds: Double) {
        if let now { scrubber.drag(to: seconds, on: now) }
    }

    func drop() {
        guard let now, let seconds = scrubber.drop(on: now, at: Self.time) else { return }
        perform(.seek(seconds))
        Task {
            try? await Task.sleep(for: .seconds(Scrubber.patience))
            scrubber.expire(at: Self.time)
        }
    }

    func cancelDrag() { scrubber.cancel() }

    private static var time: Double { Date.now.timeIntervalSince1970 }
}
