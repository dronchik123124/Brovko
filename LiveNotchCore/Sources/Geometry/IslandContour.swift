import CoreGraphics

/// The outline of the island for one frame. The space starts in the middle of the top edge
/// of the screen, x grows to the right and y grows down.
public struct IslandContour: Equatable, Sendable {
    public var left: CGFloat
    public var right: CGFloat
    public var top: CGFloat
    public var bottom: CGFloat
    /// Attached to the screen edge: how far the top corners flare out. Floating: how round they are.
    public var topRadius: CGFloat
    public var bottomRadius: CGFloat
    public var isFloating: Bool

    public init(left: CGFloat, right: CGFloat, top: CGFloat = 0, bottom: CGFloat, topRadius: CGFloat, bottomRadius: CGFloat, isFloating: Bool = false) {
        self.left = left
        self.right = right
        self.top = top
        self.bottom = bottom
        self.topRadius = topRadius
        self.bottomRadius = bottomRadius
        self.isFloating = isFloating
    }

    /// An attached shape goes on a little above the screen, where its window may reach too.
    static let overhang: CGFloat = 2

    public var width: CGFloat { right - left }
    public var height: CGFloat { bottom - top }

    /// The straight body without the flared corners.
    public var body: CGRect { CGRect(x: left, y: top, width: max(width, 0), height: max(height, 0)) }

    public func contains(_ point: CGPoint, margin: CGFloat = 0) -> Bool {
        body.insetBy(dx: -margin, dy: -margin).contains(point)
    }

    public func path() -> CGPath { path(isOpen: false) }

    /// The visible edge, for drawing a thin line along it. A shape attached to the top of the screen
    /// has no line there, otherwise it would shine right next to the camera.
    public func edge() -> CGPath { path(isOpen: !isFloating) }

    private func path(isOpen: Bool) -> CGPath {
        let path = CGMutablePath()
        guard width > 0.5, height > 0.5 else { return path }
        let half = width / 2

        if isFloating {
            let limit = min(half, height / 2)
            let topCorner = Corner(radius: topRadius, limit: limit)
            let bottomCorner = Corner(radius: bottomRadius, limit: limit)
            path.move(to: CGPoint(x: left, y: top + topCorner.reach))
            topCorner.add(to: path, at: CGPoint(x: left, y: top), from: CGVector(dx: 0, dy: 1), to: CGVector(dx: 1, dy: 0))
            topCorner.add(to: path, at: CGPoint(x: right, y: top), from: CGVector(dx: -1, dy: 0), to: CGVector(dx: 0, dy: 1))
            bottomCorner.add(to: path, at: CGPoint(x: right, y: bottom), from: CGVector(dx: 0, dy: -1), to: CGVector(dx: -1, dy: 0))
            bottomCorner.add(to: path, at: CGPoint(x: left, y: bottom), from: CGVector(dx: 1, dy: 0), to: CGVector(dx: 0, dy: -1))
            path.closeSubpath()
            return path
        }

        let flare = Corner(radius: topRadius, limit: height * 0.45)
        let corner = Corner(radius: bottomRadius, limit: min(half, height - flare.reach))
        if isOpen {
            path.move(to: CGPoint(x: left - flare.reach, y: top))
        } else {
            path.move(to: CGPoint(x: left - flare.reach, y: top - Self.overhang))
        }
        flare.add(to: path, at: CGPoint(x: left, y: top), from: CGVector(dx: -1, dy: 0), to: CGVector(dx: 0, dy: 1))
        corner.add(to: path, at: CGPoint(x: left, y: bottom), from: CGVector(dx: 0, dy: -1), to: CGVector(dx: 1, dy: 0))
        corner.add(to: path, at: CGPoint(x: right, y: bottom), from: CGVector(dx: -1, dy: 0), to: CGVector(dx: 0, dy: -1))
        flare.add(to: path, at: CGPoint(x: right, y: top), from: CGVector(dx: 0, dy: 1), to: CGVector(dx: 1, dy: 0))
        if !isOpen {
            path.addLine(to: CGPoint(x: right + flare.reach, y: top - Self.overhang))
            path.closeSubpath()
        }
        return path
    }
}

/// A corner that eases into its curve like the ones macOS draws. When there is no room for the
/// long easing it turns into a plain quarter circle, so a small pill still has round ends.
struct Corner {
    /// How much longer than its radius a fully eased corner is.
    static let easing: CGFloat = 1.528665

    let radius: CGFloat
    let reach: CGFloat
    private let smoothness: CGFloat

    init(radius: CGFloat, limit: CGFloat) {
        let room = max(limit, 0)
        let fitted = min(max(radius, 0), room)
        self.radius = fitted
        guard fitted > 0 else {
            reach = 0
            smoothness = 0
            return
        }
        smoothness = min(max((room / fitted - 1) / (Self.easing - 1), 0), 1)
        reach = fitted * (1 + smoothness * (Self.easing - 1))
    }

    // Distances from the corner along both sides, for a radius of 1: three curves, first half only.
    // The second half mirrors the first one.
    private static let eased: [CGPoint] = [
        CGPoint(x: 1.528665, y: 0), CGPoint(x: 1.088493, y: 0), CGPoint(x: 0.868407, y: 0),
        CGPoint(x: 0.631494, y: 0.074911), CGPoint(x: 0.372824, y: 0.169060),
    ]
    private static let circular: [CGPoint] = [
        CGPoint(x: 1, y: 0), CGPoint(x: 0.873834, y: 0), CGPoint(x: 0.748791, y: 0.023912),
        CGPoint(x: 0.631494, y: 0.070406), CGPoint(x: 0.375060, y: 0.172056),
    ]

    /// Continues the path from `corner + from * reach` to `corner + to * reach`.
    func add(to path: CGMutablePath, at corner: CGPoint, from: CGVector, to: CGVector) {
        guard radius > 0 else {
            path.addLine(to: corner)
            return
        }
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            CGPoint(
                x: corner.x + (from.dx * along + to.dx * across) * radius,
                y: corner.y + (from.dy * along + to.dy * across) * radius
            )
        }
        let p = zip(Self.circular, Self.eased).map { round, soft in
            CGPoint(x: round.x + (soft.x - round.x) * smoothness, y: round.y + (soft.y - round.y) * smoothness)
        }
        path.addLine(to: point(p[0].x, p[0].y))
        path.addCurve(to: point(p[3].x, p[3].y), control1: point(p[1].x, p[1].y), control2: point(p[2].x, p[2].y))
        path.addCurve(to: point(p[3].y, p[3].x), control1: point(p[4].x, p[4].y), control2: point(p[4].y, p[4].x))
        path.addCurve(to: point(p[0].y, p[0].x), control1: point(p[2].y, p[2].x), control2: point(p[1].y, p[1].x))
    }
}
