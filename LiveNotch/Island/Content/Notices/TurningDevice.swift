import AppKit
import LiveNotchCore
import SwiftUI

/// Turns a device around by showing one view after another. Core Animation does it, the app itself sleeps meanwhile.
final class TurningDeviceView: NSView {
    private static let key = "contentsRect"
    private let picture = CALayer()
    private var kind: Device.Kind?
    private var isTurning = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.addSublayer(picture)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // Between two pixels the small picture would get blurry
        picture.frame = backingAlignedRect(bounds, options: .alignAllEdgesNearest)
        CATransaction.commit()
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// - Parameter since: when the turn begins or began. Without it the device stands still.
    func show(_ sheet: DeviceSheet, spring: SpringCurve, since: Double?) {
        // The news may change while the same device is in sight, and that is no reason to jump to its back
        guard sheet.kind != kind || (since == nil && isTurning) else { return }
        kind = sheet.kind
        isTurning = since != nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        picture.removeAllAnimations()
        picture.contents = sheet.picture
        picture.contentsRect = sheet.place(of: sheet.views.front)
        guard let since else { return }

        let film = sheet.views.turn(with: spring)
        let animation = CAKeyframeAnimation(keyPath: Self.key)
        animation.calculationMode = .discrete
        animation.values = film.views.map { NSValue(rect: sheet.place(of: $0)) }
        animation.keyTimes = (film.times + [film.length]).map { NSNumber(value: $0 / film.length) }
        animation.duration = film.length
        animation.beginTime = picture.convertTime(since, from: nil)
        animation.fillMode = .backwards
        animation.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        picture.add(animation, forKey: Self.key)
    }
}

/// A model of a device that comes round from its back and stops in front of the person.
struct TurningDevice: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sheet: DeviceSheet
    /// When it turns. Nothing for a device that only stands there.
    var since: Double?
    let height: CGFloat

    private var size: CGSize { CGSize(width: height * CGFloat(sheet.views.width) / CGFloat(sheet.views.height), height: height) }

    func makeNSView(context: Context) -> TurningDeviceView { TurningDeviceView(frame: CGRect(origin: .zero, size: size)) }

    func updateNSView(_ view: TurningDeviceView, context: Context) {
        view.show(sheet, spring: Motion().spring(for: .deviceTurn), since: reduceMotion ? nil : since)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: TurningDeviceView, context: Context) -> CGSize? { size }
}
