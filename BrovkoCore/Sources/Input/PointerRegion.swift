import CoreGraphics

/// Decides whether the pointer is on the island while the island itself keeps moving.
public struct PointerRegion: Equatable, Sendable {
    /// The pointer has to go this far out before it counts as gone, otherwise it would
    /// flicker on the border of a shape that breathes.
    static let stickiness: CGFloat = 5
    static let cardStickiness: CGFloat = 12
    static let farAway: CGFloat = 60
    static let edgeZone = CGSize(width: 190, height: 1.5)

    public var drawn: IslandContour
    public var layout: IslandLayout

    public init(drawn: IslandContour, layout: IslandLayout) {
        self.drawn = drawn
        self.layout = layout
    }

    public func contains(_ point: CGPoint, wasInside: Bool) -> Bool {
        if isTouchingTheEdge(point) { return true }
        if layout.content == .card {
            // A fast pointer can run ahead of the opening card, so its future place counts too
            let margin = wasInside ? Self.cardStickiness : 0
            return drawn.contains(point, margin: margin) || layout.contour.contains(point, margin: margin)
        }
        return drawn.contains(point, margin: wasInside ? Self.stickiness : 0)
    }

    /// Pointer moves are worth watching only after it gets here.
    public var wakeZone: CGRect {
        let body = layout.contour.body
        guard layout.contour.isFloating, body.maxY <= 0 else { return body }
        return CGRect(x: -Self.edgeZone.width / 2, y: 0, width: Self.edgeZone.width, height: Self.edgeZone.height)
    }

    public func isFar(_ point: CGPoint) -> Bool {
        !drawn.contains(point, margin: Self.farAway) && !layout.contour.contains(point, margin: Self.farAway)
    }

    /// A capsule is invisible at rest, so the middle of the top edge stands in for it.
    private func isTouchingTheEdge(_ point: CGPoint) -> Bool {
        layout.contour.isFloating && abs(point.x) <= Self.edgeZone.width / 2 && point.y >= 0 && point.y <= Self.edgeZone.height
    }
}
