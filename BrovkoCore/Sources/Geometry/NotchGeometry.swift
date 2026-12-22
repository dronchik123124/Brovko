import CoreGraphics

/// What a screen reports about itself. Kept apart from NSScreen so the maths can be tested.
/// Rectangles use the global AppKit space: the origin is at the bottom left.
public struct ScreenMetrics: Equatable, Sendable {
    public var frame: CGRect
    public var topInset: CGFloat
    public var leftOfNotch: CGRect?
    public var rightOfNotch: CGRect?
    public var menuBarHeight: CGFloat
    public var scale: CGFloat
    /// The newest MacBook Pro draws its own island around the camera, and no public API tells it from a notch.
    public var hasSystemIsland: Bool

    public init(
        frame: CGRect,
        topInset: CGFloat = 0,
        leftOfNotch: CGRect? = nil,
        rightOfNotch: CGRect? = nil,
        menuBarHeight: CGFloat = 24,
        scale: CGFloat = 2,
        hasSystemIsland: Bool = false
    ) {
        self.frame = frame
        self.topInset = topInset
        self.leftOfNotch = leftOfNotch
        self.rightOfNotch = rightOfNotch
        self.menuBarHeight = menuBarHeight
        self.scale = scale
        self.hasSystemIsland = hasSystemIsland
    }
}

/// Small corrections from the Tuning card in the settings.
public struct NotchTuning: Equatable, Sendable, Codable {
    public static let range: ClosedRange<Double> = -20...20

    public var width: Double
    public var height: Double

    public init(width: Double = 0, height: Double = 0) {
        self.width = width
        self.height = height
    }
}

/// Where the island lives on one screen and what it looks like at rest.
public struct NotchGeometry: Equatable, Sendable {
    public enum Style: Equatable, Sendable {
        /// Grows out of the hardware notch.
        case notch
        /// The same shape on a screen without a notch, always visible.
        case drawnNotch
        /// Hangs below the top edge and is invisible at rest.
        case capsule
    }

    public var style: Style
    public var restSize: CGSize
    /// The middle of the island on the top edge of the screen, in the global space.
    public var anchor: CGPoint
    /// How far below the top edge the island hangs.
    public var gap: CGFloat
    public var scale: CGFloat

    static let drawnNotchWidth: CGFloat = 185
    static let capsuleWidth: CGFloat = 150
    static let capsuleGap: CGFloat = 6

    public init(screen: ScreenMetrics, tuning: NotchTuning = NotchTuning(), forceDrawnNotch: Bool = false) {
        let top = screen.frame.maxY
        var middle = screen.frame.midX
        var size: CGSize
        scale = screen.scale

        if let notch = Self.hardwareNotch(of: screen), !screen.hasSystemIsland {
            style = .notch
            size = notch.size
            middle = notch.midX
            gap = 0
        } else if forceDrawnNotch, !screen.hasSystemIsland {
            style = .drawnNotch
            size = CGSize(width: Self.drawnNotchWidth, height: max(screen.menuBarHeight, 24))
            gap = 0
        } else {
            style = .capsule
            size = CGSize(width: Self.capsuleWidth, height: 32)
            gap = screen.topInset + Self.capsuleGap
        }

        size.width = max(size.width + tuning.width, 40)
        size.height = max(size.height + tuning.height, 16)
        restSize = size
        anchor = CGPoint(x: middle, y: top)
    }

    public static func hardwareNotch(of screen: ScreenMetrics) -> CGRect? {
        guard screen.topInset > 0, let left = screen.leftOfNotch, let right = screen.rightOfNotch else { return nil }
        let width = right.minX - left.maxX
        guard width > 0 else { return nil }
        return CGRect(x: left.maxX, y: screen.frame.maxY - screen.topInset, width: width, height: screen.topInset)
    }

    /// A window of a constant size around the island, aligned to whole pixels so the shape stays sharp.
    public func windowFrame(canvas: CGSize) -> CGRect {
        let x = ((anchor.x - canvas.width / 2) * scale).rounded() / scale
        return CGRect(x: x, y: anchor.y - canvas.height, width: canvas.width, height: canvas.height)
    }
}
