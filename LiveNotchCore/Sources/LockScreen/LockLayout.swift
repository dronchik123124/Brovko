import CoreGraphics

/// Where our panel stands on the lock screen: under the clock and well above the picture and the password field.
public enum LockLayout {
    public static let size = CGSize(width: 400, height: 86)
    /// Shares of the height that belong to macOS.
    static let clock = 0.4
    static let password = 0.3

    /// The origin is at the bottom left, as everywhere in AppKit.
    public static func frame(on screen: CGRect) -> CGRect {
        CGRect(
            x: (screen.midX - size.width / 2).rounded(), y: (screen.minY + screen.height * password).rounded(.up),
            width: size.width, height: size.height
        )
    }
}
