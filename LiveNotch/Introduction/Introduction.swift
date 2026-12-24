import AppKit
import LiveNotchCore
import Observation

/// What happens in the window of the first launch: its pages, the shows on its own notch and the gestures to try there.
@MainActor
@Observable
final class Introduction {
    enum Page: Int, CaseIterable {
        case hello, life, gestures, setup, ready
    }

    let player: StagePlayer
    private(set) var page = Page.hello
    private(set) var tour = Tour.music
    /// Nothing after the last one.
    private(set) var lesson: Lesson?
    private(set) var learned: Set<Lesson> = []
    /// The gesture has been shown, now the island waits for the person.
    private(set) var isYourTurn = false
    private(set) var isPointerOnNotch = false
    /// A swipe beside the notch is a new number.
    private(set) var misses = 0
    /// Counted from the middle of the top edge. The eyes follow it.
    private(set) var pointer = CGPoint(x: 0, y: 300)

    @ObservationIgnored private var show: Task<Void, any Error>?
    @ObservationIgnored private var way = CGSize.zero
    @ObservationIgnored private var lastTouch = -Double.infinity
    @ObservationIgnored private let haptics = Haptics()

    private var island: StageIsland { player.island }

    init(settings: AppSettings, characters: [SpriteSheet], reduceMotion: Bool) {
        let island = StageIsland(like: settings, characters: characters, reduceMotion: reduceMotion)
        player = StagePlayer(.nothing, island: island)
        player.felt = { [weak self] haptic in
            guard let self, page == .gestures, isPointerOnNotch else { return }
            haptics.play(haptic)
        }
    }

    func turn(to page: Page) {
        clear()
        self.page = page
        switch page {
        case .life: present(.music)
        case .gestures: teach(Lesson.allCases.first { !learned.contains($0) })
        case .hello, .setup, .ready: break
        }
    }

    /// Shows one thing on the notch, then the next one, round and round.
    func present(_ first: Tour) {
        clear()
        show = Task { [weak self] in
            let tours = Tour.allCases
            var index = tours.firstIndex(of: first) ?? 0
            while let self {
                tour = tours[index]
                try await player.perform(tour.script)
                index = (index + 1) % tours.count
            }
        }
    }

    /// Shows one thing and stops there.
    func answer(_ tour: Tour) {
        clear()
        show = Task { [weak self] in try await self?.player.perform(tour.script) }
    }

    /// Shows the gesture once and then waits until the person repeats it.
    func teach(_ lesson: Lesson?) {
        show?.cancel()
        player.stop()
        self.lesson = lesson
        isYourTurn = false
        guard let lesson else { return }
        show = Task { [weak self] in
            guard let self else { return }
            try await prepare(lesson)
            try await IslandClock.shared.wait(0.9)
            player.begin(.swipe(lesson.swipe))
            try await IslandClock.shared.wait(1.8)
            try await prepare(lesson)
            isYourTurn = true
            while true {
                try await IslandClock.shared.wait(1.3)
                guard ProcessInfo.processInfo.systemUptime - lastTouch > 1.2 else { continue }
                try await prepare(lesson)
                player.hint(lesson.swipe)
                try await IslandClock.shared.wait(1.1)
            }
        }
    }

    func stop() {
        clear()
        island.stop()
    }

    func pointerMoved(to point: CGPoint) {
        pointer = point
        guard page == .gestures else { return }
        island.follow(pointer: point)
        if island.state.isPointerInside != isPointerOnNotch { isPointerOnNotch.toggle() }
    }

    func clicked() {
        if page == .gestures, !isPointerOnNotch { island.send(.clickedOutside) }
    }

    func scrolled(_ sample: SwipeRecognizer.Sample) {
        guard page == .gestures else { return }
        if sample.phase != .momentum { follow(sample) }
        guard isPointerOnNotch else { return }
        if let direction = island.follow(sample), let lesson, lesson.isLearned(by: direction) { finish(lesson) }
    }

    private func clear() {
        show?.cancel()
        player.stop()
        player.begin(.pointer(.away))
        island.reset()
        isYourTurn = false
        isPointerOnNotch = false
    }

    private func prepare(_ lesson: Lesson) async throws {
        // A swipe up would only send the news away
        while island.state.overlay != nil { try await IslandClock.shared.wait(0.1) }
        for action in lesson.preparation(for: island.state) { player.begin(action) }
    }

    private func finish(_ lesson: Lesson) {
        learned.insert(lesson)
        show?.cancel()
        player.stop()
        isYourTurn = false
        show = Task { [weak self] in
            try await IslandClock.shared.wait(1.3)
            self?.teach(Lesson.allCases.first { self?.learned.contains($0) == false })
        }
    }

    /// Draws what the real fingers do.
    private func follow(_ sample: SwipeRecognizer.Sample) {
        lastTouch = ProcessInfo.processInfo.systemUptime
        switch sample.phase {
        case .began:
            way = .zero
            // Somebody who already knows it does not have to look on
            if !isYourTurn, let lesson, !learned.contains(lesson) {
                player.stop()
                for action in lesson.preparation(for: island.state) { player.begin(action) }
                isYourTurn = true
            }
            if !isPointerOnNotch { misses += 1 }
        case .changed: break
        case .ended, .cancelled, .momentum:
            var fingers = player.fingers
            fingers.isDown = false
            return player.show(fingers)
        }
        way.width += sample.dx
        way.height += sample.dy
        let isAcross = abs(way.width) > abs(way.height)
        let length = isAcross ? way.width : way.height
        let direction: SwipeDirection = isAcross ? (length > 0 ? .right : .left) : (length > 0 ? .down : .up)
        player.show(StagePlayer.Fingers(isDown: true, direction: abs(length) < 4 ? lesson?.swipe ?? .down : direction, way: min(1, abs(length) / 80)))
    }
}
