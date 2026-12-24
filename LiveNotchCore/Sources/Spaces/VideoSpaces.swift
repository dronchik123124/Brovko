import CoreGraphics

/// Which fullscreen Spaces show a video and not just an app with a large window. While a video plays, its app asks
/// macOS to keep the screen on, and its window leaves no room for tabs and buttons.
public struct VideoSpaces: Equatable, Sendable {
    /// The app that plays in each of them.
    private var players: [UInt64: Int32] = [:]

    public init() {}

    public func contains(_ space: UInt64) -> Bool { players[space] != nil }

    /// - Parameters:
    ///   - space: a fullscreen one, in sight on this display.
    ///   - awake: the apps that keep the screen on right now.
    ///   - topInset: the strip beside the camera, where fullscreen windows do not reach.
    public mutating func look(at space: UInt64, on display: CGRect, topInset: Double, windows: [WindowGlance], awake: Set<Int32>) {
        let filling = Scene(display: display, top: display.minY + topInset, windows: windows.filter { $0.layer == 0 }).fillingApps
        // A paused video lets the screen sleep, but it is still there
        if let player = players[space], filling.contains(player) { return }
        players[space] = filling.intersection(awake).min()
    }

    private struct Scene {
        let display: CGRect
        let top: Double
        let windows: [WindowGlance]

        /// Menu bars differ from the height of the camera by a few points.
        private static let slack = 8.0
        /// macOS shows a bare title bar of 32 pt when the pointer comes to the top edge. Bars with buttons are taller.
        private static let titleBar = 44.0

        var fillingApps: Set<Int32> {
            Set(windows.filter { isSeen($0) && spans($0) && startsAtTop($0) && $0.frame.maxY >= display.maxY - 1 }.map(\.app))
                .filter { !hasToolbar($0) }
        }

        /// In fullscreen the toolbar is a window of its own over the large one. Chrome leaves an empty one
        /// in this place during a video, but then its real bars wait above the edge of the screen.
        private func hasToolbar(_ app: Int32) -> Bool {
            let strips = windows.filter { $0.app == app && spans($0) && $0.frame.height < display.height / 3 }
            guard !strips.contains(where: { $0.frame.maxY <= display.minY }) else { return false }
            return strips.contains { isSeen($0) && startsAtTop($0) && $0.frame.height > Self.titleBar }
        }

        private func isSeen(_ window: WindowGlance) -> Bool { window.alpha > 0.1 }

        private func spans(_ window: WindowGlance) -> Bool {
            window.frame.minX <= display.minX + 1 && window.frame.maxX >= display.maxX - 1
        }

        private func startsAtTop(_ window: WindowGlance) -> Bool {
            window.frame.minY >= display.minY - 1 && window.frame.minY <= top + Self.slack
        }
    }
}
