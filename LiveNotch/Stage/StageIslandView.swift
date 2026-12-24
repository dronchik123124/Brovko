import LiveNotchCore
import SwiftUI

/// Shows the island of the stage with the middle of its top edge in the middle of the view.
struct StageIslandView: NSViewRepresentable {
    let island: StageIsland
    var scale: CGFloat = 1
    /// Whether the island answers to the person. Otherwise it is only a picture, and the drawn pointer is the one that clicks.
    var isLive = false

    func makeNSView(context: Context) -> StageIslandHost { StageIslandHost(island: island.view, scale: scale) }

    func updateNSView(_ host: StageIslandHost, context: Context) {
        host.scale = scale
        host.isLive = isLive
    }
}

final class StageIslandHost: NSView {
    var scale: CGFloat {
        didSet { if scale != oldValue { needsLayout = true } }
    }
    var isLive = false
    private let island: IslandView

    init(island: IslandView, scale: CGFloat) {
        self.island = island
        self.scale = scale
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(island)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        let middle = bounds.midX
        island.setFrameOrigin(CGPoint(x: middle - island.frame.width / 2, y: 0))
        // The views keep their real size and only the picture shrinks, so every text breaks where it does on the notch
        let shift = CATransform3DMakeTranslation(middle * (1 - scale), 0, 0)
        layer?.sublayerTransform = CATransform3DScale(shift, scale, scale, 1)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard isLive, let view = super.hitTest(point), view !== self else { return nil }
        return view
    }
}
