import SwiftUI

/// Bright where the notch hangs, so that the black shape stands out, and dark under the words.
struct IntroductionSky: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeNSView(context: Context) -> SkyView { SkyView() }
    func updateNSView(_ view: SkyView, context: Context) { view.isMoving = !reduceMotion }
}

/// The lights wander for as long as the window is open, so they are layers: Core Animation moves them by itself,
/// and the app has nothing to do.
final class SkyView: NSView {
    /// The places are counted from the middle.
    private struct Light {
        let red, green, blue: Double
        let size: Double
        let from, to: CGPoint
    }

    private static let lights = [
        Light(red: 0.30, green: 0.74, blue: 1, size: 620, from: CGPoint(x: -330, y: -250), to: CGPoint(x: -210, y: -190)),
        Light(red: 1, green: 0.50, blue: 0.62, size: 680, from: CGPoint(x: 350, y: -260), to: CGPoint(x: 230, y: -210)),
        Light(red: 1, green: 0.72, blue: 0.44, size: 380, from: CGPoint(x: 250, y: -330), to: CGPoint(x: 370, y: -240)),
        Light(red: 0.42, green: 0.30, blue: 1, size: 720, from: CGPoint(x: -240, y: 330), to: CGPoint(x: 160, y: 380)),
    ]
    private static let walk = "walk"

    private let base = CAGradientLayer()
    private let layers = SkyView.lights.map { light in
        let layer = CAGradientLayer()
        layer.type = .radial
        layer.startPoint = CGPoint(x: 0.5, y: 0.5)
        layer.endPoint = CGPoint(x: 1, y: 1)
        layer.colors = [0.62, 0].map { CGColor(srgbRed: light.red, green: light.green, blue: light.blue, alpha: $0) }
        layer.bounds.size = CGSize(width: light.size, height: light.size)
        return layer
    }

    var isMoving = false {
        didSet { if isMoving != oldValue { move() } }
    }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        base.colors = [
            CGColor(srgbRed: 0.34, green: 0.38, blue: 0.95, alpha: 1), CGColor(srgbRed: 0.40, green: 0.26, blue: 0.78, alpha: 1),
            CGColor(srgbRed: 0.15, green: 0.10, blue: 0.36, alpha: 1), CGColor(srgbRed: 0.07, green: 0.05, blue: 0.19, alpha: 1),
        ]
        base.locations = [0, 0.3, 0.62, 1]
        base.startPoint = CGPoint(x: 0.5, y: 0)
        base.endPoint = CGPoint(x: 0.5, y: 1)
        for layer in [base] + layers { self.layer?.addSublayer(layer) }
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        base.frame = bounds
        for (layer, light) in zip(layers, Self.lights) { layer.position = place(light.from) }
        CATransaction.commit()
        move()
    }

    private func place(_ point: CGPoint) -> CGPoint { CGPoint(x: bounds.midX + point.x, y: bounds.midY + point.y) }

    private func move() {
        for (layer, light) in zip(layers, Self.lights) {
            guard isMoving else { layer.removeAnimation(forKey: Self.walk); continue }
            let walk = CABasicAnimation(keyPath: "position")
            walk.fromValue = place(light.from)
            walk.toValue = place(light.to)
            walk.duration = 9
            walk.autoreverses = true
            walk.repeatCount = .infinity
            walk.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            walk.isRemovedOnCompletion = false
            // Nobody sees more frames than that in something so slow
            walk.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            layer.add(walk, forKey: Self.walk)
        }
    }
}
