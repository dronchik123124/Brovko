/// Everything that stands between the person and the desktop right now.
public struct Sight: Equatable, Sendable {
    public enum Obstacle: CaseIterable, Sendable {
        case locked
        case screenSaver
        case darkDisplays
        case sleep
        case anotherUser
    }

    public private(set) var obstacles: Set<Obstacle> = []
    /// The clock and the password field came up over a screen saver that still runs behind them.
    public private(set) var isPasswordAsked = false

    public init() {}

    public var isClear: Bool { obstacles.isEmpty }

    /// The lock screen is what the person looks at, and nothing covers it.
    public var isOnLockScreen: Bool { obstacles == [.locked] || (obstacles == [.locked, .screenSaver] && isPasswordAsked) }

    public mutating func set(_ obstacle: Obstacle, _ isThere: Bool) {
        if isThere { obstacles.insert(obstacle) } else { obstacles.remove(obstacle) }
        if obstacle == .screenSaver { isPasswordAsked = false }
    }

    /// The word about the end of a screen saver comes only with the unlock, so this is the one to go by before it.
    public mutating func askPassword(_ isAsked: Bool) { isPasswordAsked = isAsked }

    /// Nothing covers an unlocked desktop, so a lost word about the end of the screen saver does no harm.
    public mutating func unlock() {
        obstacles.subtract([.locked, .screenSaver])
        isPasswordAsked = false
    }
}
