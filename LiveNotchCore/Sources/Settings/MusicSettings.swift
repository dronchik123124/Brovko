/// The button of the open card next to the usual three.
public enum ExtraButton: String, CaseIterable, Codable, Sendable {
    case favorite
    case shuffle
    case repeats = "repeat"
    case copyLink
}

/// What the island does with music and videos.
public struct MusicSettings: Codable, Equatable, Sendable {
    public static let idleRange: ClosedRange<Double> = 2...120
    public static let peekRange: ClosedRange<Double> = 1...5

    public var isOn = true
    /// Seconds a paused track stays in the island.
    public var idleDuration = 10.0
    public var slider = BarStyle.monochrome
    /// The bars follow the real sound. macOS asks for a permission and shows a purple dot.
    public var hearsSound = false
    public var showsCompactWave = true
    public var turnsCover = true
    /// The window of the player says the same things already.
    public var hidesBehindPlayer = false
    public var cleansTitles = false
    public var extraButton = ExtraButton.shuffle
    /// Asks Music and Spotify directly and hears nothing of the other apps.
    public var asksPlayersDirectly = false
    public var peeks = true
    public var peekDuration = 2.0

    public init() {}

    mutating func clamp() {
        idleDuration = idleDuration.clamped(to: Self.idleRange)
        peekDuration = peekDuration.clamped(to: Self.peekRange)
    }
}
