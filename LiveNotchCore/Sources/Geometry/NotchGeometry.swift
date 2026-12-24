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
    /// Another display continues above the top edge.
    public var hasScreenAbove: Bool

    public init(
        frame: CGRect,
        topInset: CGFloat = 0,
        leftOfNotch: CGRect? = nil,
        rightOfNotch: CGRect? = nil,
        menuBarHeight: CGFloat = 24,
        scale: CGFloat = 2,
        hasScreenAbove: Bool = false
    ) {
        self.frame = frame
        self.topInset = topInset
        self.leftOfNotch = leftOfNotch
        self.rightOfNotch = rightOfNotch
        self.menuBarHeight = menuBarHeight
        self.scale = scale
        self.hasScreenAbove = hasScreenAbove
    }

    /// The gap in the menu bar that macOS keeps for the camera.
    public var cameraHousing: CGRect? {
        guard topInset > 0, let left = leftOfNotch, let right = rightOfNotch, right.minX > left.maxX else { return nil }
        return CGRect(x: left.maxX, y: frame.maxY - topInset, width: right.minX - left.maxX, height: topInset)
    }

    /// The newest MacBook Pro has a real island around the camera, and macOS draws its own activities there.
    /// No API tells it from a notch, but its gap is about 1.5 times wider than tall, while a notch is over 5 times.
    public var hasSystemIsland: Bool {
        guard let cameraHousing else { return false }
        return cameraHousing.width < cameraHousing.height * 3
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
    /// The camera housing itself, without the corrections from the settings. Only a hardware notch has one.
    public var housing: CGSize?
    /// The middle of the island on the top edge of the screen, in the global space.
    public var anchor: CGPoint
    /// How far below the top edge the island hangs.
    public var gap: CGFloat
    public var scale: CGFloat
    /// How far the window sticks out above the screen. A pointer pushed to the top stops exactly on the edge,
    /// just outside a window that ends there, and its clicks would go to the menu bar.
    /// With another display above there is no such stop, and a black strip would show up on it.
    public var overhang: CGFloat

    static let drawnNotchWidth: CGFloat = 185
    static let capsuleWidth: CGFloat = 150
    static let capsuleGap: CGFloat = 6

    public init(screen: ScreenMetrics, tuning: NotchTuning = NotchTuning(), forceDrawnNotch: Bool = false) {
        var size: CGSize
        scale = screen.scale

        if let notch = screen.cameraHousing, !screen.hasSystemIsland {
            style = .notch
            size = notch.size
            housing = notch.size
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

        overhang = style == .capsule || screen.hasScreenAbove ? 0 : IslandContour.overhang

        size.width = max(size.width + tuning.width, 40)
        size.height = max(size.height + tuning.height, 16)
        if style != .notch {
            // With an odd number of pixels both sides would fall between two of them and look soft
            size.width = (size.width * scale / 2).rounded() * 2 / scale
        }
        restSize = size
        // The camera is always in the middle. Some macOS versions report the areas beside it a little off.
        anchor = CGPoint(x: screen.frame.midX, y: screen.frame.maxY)
    }

    /// A window of a constant size around the island, aligned to whole pixels so the shape stays sharp.
    public func windowFrame(canvas: CGSize) -> CGRect {
        let x = ((anchor.x - canvas.width / 2) * scale).rounded() / scale
        return CGRect(x: x, y: anchor.y - canvas.height, width: canvas.width, height: canvas.height + overhang)
    }
}
