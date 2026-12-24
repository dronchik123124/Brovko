import AppKit
import LiveNotchCore
import SwiftUI

/// Plays the film of a pose. Core Animation changes the frames, the app itself sleeps meanwhile.
final class SpriteView: NSView {
    struct Film: Equatable {
        var character: ObjectIdentifier
        var steps: [SpriteSet.Step]
        /// When the pose began. A card that opens later should not play the entrance once more.
        var since: Double
        var isStill: Bool
    }

    private static let key = "contents"
    private let picture = CALayer()
    private var film: Film?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        // Sharp squares at any size
        picture.magnificationFilter = .nearest
        picture.minificationFilter = .nearest
        layer?.addSublayer(picture)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = bounds
        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ film: Film, from sheet: SpriteSheet) {
        guard film != self.film else { return }
        self.film = film
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        picture.removeAllAnimations()
        let films = film.steps.map(sheet.images)
        picture.contents = films.last?.first
        if film.isStill {
            // A transition can end in an empty cell, as in the farewell.
            if let first = films.first, !first.isEmpty { picture.contents = first[first.count / 2] }
            return
        }

        let now = picture.convertTime(CACurrentMediaTime(), from: nil)
        var begin = now - max(Date.now.timeIntervalSince1970 - film.since, 0)
        for (index, (step, images)) in zip(film.steps, films).enumerated() {
            let end = step.length.map { begin + $0 }
            defer { begin = end ?? begin }
            if let end, end <= now { continue }
            let animation = CAKeyframeAnimation(keyPath: Self.key)
            animation.calculationMode = .discrete
            animation.values = images
            animation.keyTimes = (0...images.count).map { NSNumber(value: Double($0) / Double(images.count)) }
            animation.duration = step.filmLength
            animation.repeatCount = step.times.map(Float.init) ?? .infinity
            // Until the time of the first one comes, its last frame would show
            animation.fillMode = index == 0 ? .backwards : .removed
            animation.beginTime = begin
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 30, preferred: 30)
            picture.add(animation, forKey: "step\(index)")
        }
    }
}

/// The character inside SwiftUI.
struct Sprite: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sheet: SpriteSheet
    let steps: [SpriteSet.Step]
    var since = 0.0
    let side: CGFloat

    func makeNSView(context: Context) -> SpriteView { SpriteView(frame: CGRect(x: 0, y: 0, width: side, height: side)) }

    func updateNSView(_ view: SpriteView, context: Context) {
        view.show(SpriteView.Film(character: ObjectIdentifier(sheet), steps: steps, since: since, isStill: reduceMotion), from: sheet)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SpriteView, context: Context) -> CGSize? { CGSize(width: side, height: side) }
}
