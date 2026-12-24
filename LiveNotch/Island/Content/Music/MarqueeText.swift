import AppKit
import LiveNotchCore
import QuartzCore
import SwiftUI

/// One line of white text that goes by when it does not fit. The window server moves it, this process sleeps.
struct MarqueeText: NSViewRepresentable {
    let text: String
    let size: Double
    let weight: NSFont.Weight
    var opacity = 1.0

    func makeNSView(context: Context) -> MarqueeView { MarqueeView() }

    func updateNSView(_ view: MarqueeView, context: Context) {
        view.reduceMotion = context.environment.accessibilityReduceMotion
        view.show(NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor(white: 1, alpha: opacity),
        ]))
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MarqueeView, context: Context) -> CGSize? {
        let text = nsView.textSize
        return CGSize(width: proposal.width ?? text.width, height: text.height)
    }
}

final class MarqueeView: NSView {
    var reduceMotion = false {
        didSet { if reduceMotion != oldValue { arrange() } }
    }

    private(set) var textSize = CGSize.zero
    private var text = NSAttributedString()
    private var arranged: Marquee?

    private let track = CALayer()
    private let copies = [CATextLayer(), CATextLayer()]
    private let edges = CAGradientLayer()
    private static let key = "marquee"

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        layer?.addSublayer(track)
        edges.startPoint = CGPoint(x: 0, y: 0.5)
        edges.endPoint = CGPoint(x: 1, y: 0.5)
        for copy in copies {
            copy.truncationMode = .end
            track.addSublayer(copy)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// Clicks belong to the card.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(_ text: NSAttributedString) {
        guard text != self.text else { return }
        let isFirst = self.text.length == 0
        self.text = text
        // A line that is cut short gets its dots in the layer's own font. Left at 36 points they push the line out of sight
        if text.length > 0, let font = text.attribute(.font, at: 0, effectiveRange: nil) as? NSFont {
            for copy in copies { (copy.font, copy.fontSize) = (font, font.pointSize) }
        }
        setAccessibilityValue(text.string)
        let size = text.size()
        textSize = CGSize(width: ceil(size.width), height: ceil(size.height))
        invalidateIntrinsicContentSize()
        if !isFirst {
            let fade = CATransition()
            fade.duration = Motion.fade
            layer?.add(fade, forKey: "text")
        }
        arranged = nil
        arrange()
    }

    override func layout() {
        super.layout()
        arrange()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        sharpen()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        sharpen()
    }

    private func sharpen() {
        for copy in copies { copy.contentsScale = window?.backingScaleFactor ?? 2 }
    }

    private func arrange() {
        let marquee = Marquee(textWidth: textSize.width, room: bounds.width, reduceMotion: reduceMotion)
        guard marquee != arranged else { return }
        arranged = marquee
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        track.frame = bounds
        track.removeAnimation(forKey: Self.key)
        edges.removeAnimation(forKey: Self.key)
        for (index, copy) in copies.enumerated() {
            copy.string = text
            copy.isHidden = index > 0 && !marquee.moves
            copy.frame = CGRect(
                x: Double(index) * marquee.distance, y: 0, width: marquee.moves ? textSize.width : bounds.width, height: textSize.height
            )
        }
        layer?.mask = marquee.moves ? edges : nil
        if marquee.moves {
            edges.frame = bounds
            let edge = Marquee.fade / bounds.width
            edges.colors = Self.edgeColors(front: 1)
            edges.locations = [0, NSNumber(value: edge), NSNumber(value: 1 - edge), 1]
            edges.add(softening(marquee), forKey: Self.key)
            track.add(movement(marquee), forKey: Self.key)
        }
        CATransaction.commit()
    }

    private func movement(_ marquee: Marquee) -> CAAnimation {
        let movement = CAKeyframeAnimation(keyPath: "transform.translation.x")
        movement.values = [0, 0, -marquee.distance]
        movement.keyTimes = [0, NSNumber(value: marquee.restShare), 1]
        return endless(movement, marquee)
    }

    /// The first letters are sharp while the text rests.
    private func softening(_ marquee: Marquee) -> CAAnimation {
        let softening = CAKeyframeAnimation(keyPath: "colors")
        softening.values = [1, 1, 0, 0, 1].map(Self.edgeColors)
        softening.keyTimes = [
            0, marquee.restShare, marquee.restShare + marquee.softeningShare, 1 - marquee.softeningShare, 1,
        ].map { NSNumber(value: $0) }
        return endless(softening, marquee)
    }

    private func endless(_ animation: CAKeyframeAnimation, _ marquee: Marquee) -> CAAnimation {
        animation.duration = marquee.duration
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        return animation
    }

    private static func edgeColors(front: Double) -> [CGColor] {
        [front, 1, 1, 0].map { CGColor(gray: 0, alpha: $0) }
    }
}
