/// How high the Space of the island has to be right now. It rests at the level of the Dock and the menu bar.
/// Only while a window goes into or out of fullscreen, or Mission Control opens over one, macOS puts a few Spaces
/// of its own on top for about half a second, and without a lift they would cover the island.
public struct SpaceLift: Equatable, Sendable {
    /// There are reports that a Space which stays any higher takes the swipes between desktops away from the Dock.
    public static let rest: Int32 = 0
    /// Longer than any window takes to become fullscreen, and than fingers rest halfway into Mission Control.
    public static let limit = 5.0

    /// Spaces of this kind are made by programs. The others are desktops and fullscreen windows.
    private static let made: Int32 = 3
    /// At the same level the newer Space is above the older one. The lock screen begins at 300 and has to stay above the island.
    private static let passing: ClosedRange<Int32> = 0...99

    /// What macOS 27 calls the Spaces of Mission Control, as in "window-manager-dock-layering-fullscreen-mc-entry".
    private static let overview = "dock-layering"

    /// An island that hides in Mission Control has nothing to show above it, and so it does not move
    /// under a swipe that is still going on.
    public var hidesInMissionControl = false

    private var above: [UInt64: Int32] = [:]
    private var overviews: Set<UInt64> = []

    public init() {}

    /// Something of macOS is on its way, whether the island rises for it or not.
    public var isPassing: Bool { !above.isEmpty }

    /// Mission Control is on its way over an island that hides from it.
    public var isOutranked: Bool { hidesInMissionControl && !overviews.isEmpty }

    public var level: Int32 {
        let rivals = above.filter { !hidesInMissionControl || !overviews.contains($0.key) }
        return rivals.values.max().map { $0 + 1 } ?? Self.rest
    }

    public mutating func appeared(_ space: UInt64, kind: Int32, level: Int32, name: String = "") {
        guard kind == Self.made, Self.passing.contains(level) else { return }
        above[space] = level
        if name.contains(Self.overview) { overviews.insert(space) }
    }

    public mutating func vanished(_ space: UInt64) {
        above[space] = nil
        overviews.remove(space)
    }

    /// Whatever is still there after the limit came to stay, and the island does not compete with it.
    public mutating func settle() {
        above = [:]
        overviews = []
    }
}
