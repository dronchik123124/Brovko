import AppKit
import LiveNotchCore
import QuartzCore
import SwiftUI

/// Five bars that move with the music, or dots when it is paused.
///
/// The imitated tune is a Core Animation loop: the window server plays it, and this process sleeps.
/// Only the real sound, which the person has to turn on, comes frame by frame.
/// Nothing is animated while the view cannot be seen.
final class WaveView: NSView {
    enum Source: Equatable {
        case paused
        case imitated
    }

    var source = Source.paused {
        didSet { if source != oldValue { refresh() } }
    }

    var tint = CGColor(gray: 1, alpha: 1) {
        didSet { if tint != oldValue { recolor() } }
    }

    var motion = WaveMotion(reduceMotion: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion) {
        didSet { if motion != oldValue { refresh() } }
    }

    /// Whoever hears the real sound, if anybody does.
    weak var wave: (any WaveSource)? {
        willSet { if newValue !== wave { wave?.leave(self) } }
        didSet { if oldValue !== wave { refresh() } }
    }

    static let size = CGSize(width: 20.5, height: 16)
    private static let barWidth = 2.5
    private static let gap = 2.0

    private let bars = (0..<WaveScore.barCount).map { _ in CALayer() }
    /// Where in the tune the bars were when it stopped, so the next start does not repeat the first beat.
    private var place = 0.0
    private var started: CFTimeInterval?
    /// The heights that follow the real sound. Nothing while the tune plays.
    private var heard: SIMD8<Float>?

    /// The time a bar needs to come closer to the sound by two thirds.
    private static let smoothing = 0.02

    private static let tuneKey = "tune"
    private static let moveKey = "move"
    private static let height = "bounds.size.height"

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for bar in bars {
            bar.cornerRadius = Self.barWidth / 2
            bar.bounds = CGRect(x: 0, y: 0, width: Self.barWidth, height: Self.barWidth)
            bar.backgroundColor = tint
            // Every movement here is started on purpose
            bar.actions = ["bounds": NSNull(), "position": NSNull(), "backgroundColor": NSNull()]
            layer?.addSublayer(bar)
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(accessibilityChanged),
            name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { Self.size }

    override func layout() {
        super.layout()
        let left = (bounds.width - Self.size.width) / 2
        for (index, bar) in bars.enumerated() {
            bar.position = CGPoint(x: left + Self.barWidth / 2 + Double(index) * (Self.barWidth + Self.gap), y: bounds.midY)
        }
    }

    private var canBeSeen: Bool {
        guard let window, !isHiddenOrHasHiddenAncestor else { return false }
        return window.occlusionState.contains(.visible)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        let name = NSWindow.didChangeOcclusionStateNotification
        if let window { NotificationCenter.default.removeObserver(self, name: name, object: window) }
        guard let newWindow else { return }
        NotificationCenter.default.addObserver(self, selector: #selector(visibilityChanged), name: name, object: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        refresh()
    }

    override func viewDidHide() {
        super.viewDidHide()
        refresh()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        refresh()
    }

    @objc private func visibilityChanged() {
        // Occlusion is also reported when nothing changed for the bars, and a tune that plays should go on
        if canBeSeen != (isMoving || heard != nil) { refresh() }
    }

    @objc private func accessibilityChanged() {
        motion.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var isMoving: Bool { bars[0].animation(forKey: Self.tuneKey) != nil }

    /// - Parameter levels: how loud the sound is right now, from 0 to 1 for each bar.
    func follow(_ levels: SIMD8<Float>, for time: Double) {
        guard canBeSeen, source == .imitated else { return }
        var shown = heard ?? leaveTune()
        shown += (levels - shown) * Float(1 - exp(-time / Self.smoothing))
        heard = shown
        change {
            for (index, bar) in bars.enumerated() { bar.bounds.size.height = Self.height(for: Double(shown[index])) }
        }
    }

    /// Back to the tune when there is nothing to hear.
    func imitate() {
        if heard != nil { refresh() }
    }

    /// The sound takes over the bars where the tune has left them.
    private func leaveTune() -> SIMD8<Float> {
        let heights = currentHeights()
        rememberPlace(at: CACurrentMediaTime())
        for bar in bars {
            bar.removeAnimation(forKey: Self.tuneKey)
            bar.removeAnimation(forKey: Self.moveKey)
        }
        var levels = SIMD8<Float>()
        for (index, height) in heights.enumerated() {
            levels[index] = Float((height - Self.barWidth) / (Self.size.height - Self.barWidth))
        }
        return levels
    }

    private func refresh() {
        heard = nil
        if canBeSeen { wave?.join(self) } else { wave?.leave(self) }
        guard canBeSeen else { return stand() }
        switch source {
        case .paused: settle(to: [Double](repeating: 0, count: bars.count), in: motion.fall)
        case .imitated where motion.reduceMotion: settle(to: WaveMotion.still, in: motion.rise)
        case .imitated: play()
        }
    }

    /// Up from the current heights and into the tune, without a jump at either end.
    private func play() {
        let heights = currentHeights()
        let now = CACurrentMediaTime()
        rememberPlace(at: now)
        let entry = (place + motion.rise).truncatingRemainder(dividingBy: WaveScore.duration)
        change {
            for (index, bar) in bars.enumerated() {
                let meeting = Self.height(for: WaveScore.level(of: index, at: entry))
                // Seen only if the rise and the tune do not meet exactly
                bar.bounds.size.height = meeting
                let begin = bar.convertTime(now, from: nil)

                let tune = CAKeyframeAnimation(keyPath: Self.height)
                tune.values = Self.tuneHeights[index]
                tune.duration = WaveScore.duration
                tune.repeatCount = .infinity
                tune.timeOffset = entry
                // No backwards fill here: it would cover the rise, whichever of the two was added last
                tune.beginTime = begin + motion.rise
                Self.limitRate(of: tune)

                let rise = CABasicAnimation(keyPath: Self.height)
                rise.fromValue = heights[index]
                rise.toValue = meeting
                rise.duration = motion.rise
                rise.beginTime = begin
                // The first frame can belong to a moment just before this one
                rise.fillMode = .backwards
                rise.timingFunction = CAMediaTimingFunction(name: .easeOut)

                bar.add(tune, forKey: Self.tuneKey)
                bar.add(rise, forKey: Self.moveKey)
            }
        }
        started = now
    }

    private func settle(to levels: [Double], in duration: Double) {
        let heights = currentHeights()
        let now = CACurrentMediaTime()
        rememberPlace(at: now)
        change {
            for (index, bar) in bars.enumerated() {
                let target = Self.height(for: levels[index])
                bar.removeAnimation(forKey: Self.tuneKey)
                bar.bounds.size.height = target
                guard abs(heights[index] - target) > 0.01 else {
                    bar.removeAnimation(forKey: Self.moveKey)
                    continue
                }
                let move = CABasicAnimation(keyPath: Self.height)
                move.fromValue = heights[index]
                move.toValue = target
                move.duration = duration
                move.beginTime = bar.convertTime(now, from: nil) + Double(index) * motion.stagger
                move.fillMode = .backwards
                move.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.1, 1)
                bar.add(move, forKey: Self.moveKey)
            }
        }
    }

    /// Nobody looks, so the bars simply take their resting place.
    private func stand() {
        rememberPlace(at: CACurrentMediaTime())
        change {
            for bar in bars {
                bar.removeAllAnimations()
                bar.bounds.size.height = Self.height(for: 0)
            }
        }
    }

    private func recolor() {
        let shown = bars[0].presentation()?.backgroundColor ?? bars[0].backgroundColor
        change {
            for bar in bars {
                bar.backgroundColor = tint
                guard canBeSeen else { continue }
                let fade = CABasicAnimation(keyPath: "backgroundColor")
                fade.fromValue = shown
                fade.toValue = tint
                fade.duration = motion.recolor
                bar.add(fade, forKey: "color")
            }
        }
    }

    private func currentHeights() -> [Double] {
        bars.map { bar in Double((bar.presentation() ?? bar).bounds.height) }
    }

    private func rememberPlace(at now: CFTimeInterval) {
        guard let started else { return }
        place = (place + now - started).truncatingRemainder(dividingBy: WaveScore.duration)
        self.started = nil
    }

    private func change(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }

    private static let tuneHeights: [[NSNumber]] = WaveScore.levels.map { row in
        row.map { NSNumber(value: height(for: $0)) }
    }

    private static func height(for level: Double) -> Double {
        barWidth + min(max(level, 0), 1) * (size.height - barWidth)
    }

    private static func limitRate(of animation: CAAnimation) {
        animation.preferredFrameRateRange = CAFrameRateRange(
            minimum: WaveMotion.frameRate / 2, maximum: WaveMotion.frameRate, preferred: WaveMotion.frameRate
        )
    }
}

/// The wave inside SwiftUI.
struct WaveBars: NSViewRepresentable {
    let isPlaying: Bool
    let tint: BarColor
    var wave: (any WaveSource)?

    func makeNSView(context: Context) -> WaveView { WaveView(frame: CGRect(origin: .zero, size: WaveView.size)) }

    func updateNSView(_ view: WaveView, context: Context) {
        view.tint = CGColor(srgbRed: tint.red, green: tint.green, blue: tint.blue, alpha: 1)
        view.source = isPlaying ? .imitated : .paused
        view.wave = wave
    }

    static func dismantleNSView(_ view: WaveView, coordinator: ()) { view.wave = nil }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: WaveView, context: Context) -> CGSize? { WaveView.size }
}
