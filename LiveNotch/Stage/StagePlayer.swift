import LiveNotchCore
import Observation
import SwiftUI

/// Plays a script on the stage, again and again: moves the drawn pointer and the fingers, and tells the island about it.
@MainActor
@Observable
final class StagePlayer {
    struct Fingers: Equatable {
        var isDown = false
        var direction = SwipeDirection.down
        /// From 0 to 1.
        var way = 0.0
    }

    /// A screenshot, with the island or without it.
    struct Photo: Equatable {
        var number: Int
        var hasIsland: Bool
    }

    let island: StageIsland
    let script: DemoScript
    @ObservationIgnored var felt: (IslandEffect.Haptic) -> Void = { _ in }

    private(set) var place = DemoAction.Place.away
    private(set) var isPressed = false
    private(set) var fingers = Fingers()
    /// Every tap of the trackpad is a new number.
    private(set) var taps = 0
    private(set) var isKeyDown = false
    private(set) var scene = DemoAction.Scene.desktop
    private(set) var isSwitchOn = false
    private(set) var photo: Photo?
    /// What the indicator of macOS shows, while it is there.
    private(set) var system: HUD?

    @ObservationIgnored private let playsOnce: Bool
    @ObservationIgnored private var tasks: [Int: Task<Void, any Error>] = [:]
    @ObservationIgnored private var count = 0

    init(_ script: DemoScript, island: StageIsland, playsOnce: Bool = false) {
        self.script = script
        self.island = island
        self.playsOnce = playsOnce
        for action in script.opening {
            island.prepare(action)
            if case .turn(let isOn) = action { turn(isOn) }
            for cue in action.cues { island.send(cue.event) }
        }
        if !script.opening.isEmpty { island.settle() }
        island.asked = { [weak self] effect in
            guard let self else { return }
            if case .haptic(let haptic) = effect {
                taps += 1
                felt(haptic)
            }
            if let answer = DemoAction(answering: effect) { begin(answer) }
        }
    }

    func play() {
        // It goes on for ever, so between the rounds nothing here may keep the player alive
        tasks[0] = Task { [weak self, playsOnce] in
            repeat {
                guard let self else { return }
                try await perform(script)
            } while !playsOnce
        }
    }

    /// Once from the beginning to the end.
    func perform(_ script: DemoScript) async throws {
        for step in script.steps {
            try await IslandClock.shared.wait(step.pause)
            begin(step.action)
        }
        try await IslandClock.shared.wait(script.rest)
    }

    /// Everything that was about to happen will not.
    func stop() {
        for task in tasks.values { task.cancel() }
        tasks = [:]
        fingers.isDown = false
        isPressed = false
        isKeyDown = false
    }

    /// The fingers alone, while the island waits for the real ones.
    func hint(_ direction: SwipeDirection) { run { try await $0.drag(direction, isFelt: false) } }

    /// The fingers of the person on the drawn trackpad.
    func show(_ fingers: Fingers) {
        if fingers.isDown == self.fingers.isDown { self.fingers = fingers } else { withAnimation(.easeOut(duration: 0.15)) { self.fingers = fingers } }
    }

    private func run(_ work: @escaping @MainActor (StagePlayer) async throws -> Void) {
        count += 1
        let number = count
        tasks[number] = Task { [weak self] in
            guard let self else { return }
            defer { tasks[number] = nil }
            try await work(self)
        }
    }

    func begin(_ action: DemoAction) {
        island.prepare(action)
        for cue in action.cues {
            guard cue.delay > 0 else {
                island.send(cue.event)
                continue
            }
            run { player in
                try await IslandClock.shared.wait(cue.delay)
                player.island.send(cue.event)
            }
        }
        switch action {
        case .pointer(let place): withAnimation(.spring(duration: DemoAction.travel, bounce: 0.08)) { self.place = place }
        case .click: run { try await $0.click() }
        case .swipe(let direction): run { try await $0.drag(direction) }
        case .press(let hud): run { try await $0.press(hud) }
        case .scene(let scene): withAnimation(.smooth(duration: 0.55)) { self.scene = scene }
        case .photograph: run { try await $0.photograph() }
        case .turn(let isOn): withAnimation(.easeInOut(duration: 0.2)) { turn(isOn) }
        default: break
        }
    }

    private func turn(_ isOn: Bool) {
        isSwitchOn = isOn
        guard let toggle = script.toggle else { return }
        // Hidden texts come back under the same notice, so the change is seen in place
        withAnimation(.easeInOut(duration: Motion.fade)) { island.change { $0[keyPath: toggle.field] = isOn } }
    }

    private func click() async throws {
        withAnimation(.easeOut(duration: 0.09)) { isPressed = true }
        try await IslandClock.shared.wait(0.13)
        withAnimation(.easeOut(duration: 0.16)) { isPressed = false }
    }

    private func drag(_ direction: SwipeDirection, isFelt: Bool = true) async throws {
        let isNatural = script.toggle != .naturalSwipes || isSwitchOn
        fingers = Fingers(direction: isNatural ? direction : direction.opposite)
        withAnimation(.easeOut(duration: DemoAction.touch.landing)) { fingers.isDown = true }
        try await IslandClock.shared.wait(DemoAction.touch.landing)
        withAnimation(.easeInOut(duration: DemoAction.touch.travel)) { fingers.way = 1 }
        // The shape is pulled until the swipe counts, the way it is under real fingers
        let frames = 9
        for frame in 1...frames {
            if isFelt { island.pull(direction, by: 40 * Double(frame) / Double(frames)) }
            try await IslandClock.shared.wait(DemoAction.touch.travel * 0.7 / Double(frames))
        }
        if isFelt { island.release() }
        try await IslandClock.shared.wait(DemoAction.touch.travel * 0.5)
        withAnimation(.easeOut(duration: 0.22)) { fingers.isDown = false }
    }

    private func press(_ hud: HUD) async throws {
        withAnimation(.easeOut(duration: 0.07)) { isKeyDown = true }
        if script.toggle == .volumeKeys || script.toggle == .brightnessKeys, !isSwitchOn {
            withAnimation(.easeOut(duration: 0.15)) { system = hud }
        }
        try await IslandClock.shared.wait(0.15)
        withAnimation(.easeOut(duration: 0.12)) { isKeyDown = false }
        guard system == hud else { return }
        try await IslandClock.shared.wait(1.4)
        // Another press has given it more time
        if system == hud { withAnimation(.easeIn(duration: 0.3)) { system = nil } }
    }

    private func photograph() async throws {
        let next = Photo(number: (photo?.number ?? 0) + 1, hasIsland: !isSwitchOn)
        withAnimation(.spring(duration: 0.45, bounce: 0.15)) { photo = next }
        try await IslandClock.shared.wait(2)
        withAnimation(.easeIn(duration: 0.3)) { photo = nil }
    }
}
