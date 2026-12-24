import CoreGraphics

/// One window from the list that macOS gives of everything on screen.
public struct WindowGlance: Equatable, Sendable {
    public var owner: String
    public var layer: Int
    /// Counted from the top left corner of the main display, as in the list itself.
    public var frame: CGRect
    /// The number of the process it belongs to.
    public var app: Int32
    public var alpha: Double

    public init(owner: String, layer: Int, frame: CGRect, app: Int32 = 0, alpha: Double = 1) {
        self.owner = owner
        self.layer = layer
        self.frame = frame
        self.app = app
        self.alpha = alpha
    }
}

/// Mission Control or the spread windows of one app, recognized by what macOS itself draws for them.
/// Show Desktop is not one of them: the windows move away then, and the island stays where it is.
public enum Overview {
    public static func isOpen(_ windows: [WindowGlance], displays: [CGRect]) -> Bool {
        windows.contains { window in displays.contains { isPart(window, on: $0) } }
    }

    private static func isPart(_ window: WindowGlance, on display: CGRect) -> Bool {
        // Less than a point is only rounding
        let frame = window.frame.insetBy(dx: -1, dy: -1)
        switch (window.owner, window.layer) {
        // The shield behind the windows. An icon of Stage Manager can be at the same level, so the size matters
        case ("WindowManager", 19): return frame.contains(display)
        // The row of desktops at the top. Over a fullscreen window it comes half a second before the shield
        case ("WindowManager", 14): return frame.contains(CGRect(x: display.minX, y: display.minY, width: display.width, height: 1))
        // Up to macOS 26 all of this belonged to the Dock
        case ("Dock", 18): return frame.contains(display)
        default: return false
        }
    }
}
