import AppKit
import QuartzCore

/// Calls back before every frame of the display while something moves, and sleeps the rest of the time.
@MainActor
final class FrameDriver: NSObject {
    /// After a hiccup the motion goes on from where it was instead of leaping over the lost time.
    private static let longestStep = 1.0 / 30

    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private let step: @MainActor (Double) -> Bool

    /// - Parameter step: gets the time since the last frame and returns whether there is more to come.
    init(view: NSView, step: @escaping @MainActor (Double) -> Bool) {
        self.step = step
        super.init()
        let link = view.displayLink(target: self, selector: #selector(tick))
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func start() {
        guard let link, link.isPaused else { return }
        last = nil
        link.isPaused = false
    }

    func pause() { link?.isPaused = true }

    /// The link holds on to this object, so it has to be let go by hand.
    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let elapsed = link.targetTimestamp - (last ?? link.timestamp)
        last = link.targetTimestamp
        if !step(min(max(elapsed, 0), Self.longestStep) / IslandClock.shared.slowdown) { link.isPaused = true }
    }
}
