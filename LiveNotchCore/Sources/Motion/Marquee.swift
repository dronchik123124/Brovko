/// A line of text that is too long for its place: it rests, goes by once and rests again.
public struct Marquee: Equatable, Sendable {
    /// Between the end of the text and its next beginning.
    public static let gap = 36.0
    /// The width of the soft edge where the text disappears.
    public static let fade = 14.0
    private static let speed = 28.0
    private static let rest = 2.5

    public var textWidth: Double
    public var room: Double
    public var reduceMotion: Bool

    public init(textWidth: Double, room: Double, reduceMotion: Bool = false) {
        self.textWidth = textWidth
        self.room = room
        self.reduceMotion = reduceMotion
    }

    public var isTooLong: Bool { room > 0 && textWidth > room + 0.5 }
    public var moves: Bool { isTooLong && !reduceMotion }
    /// After this way the second copy of the text stands where the first one was.
    public var distance: Double { textWidth + Self.gap }
    public var duration: Double { Self.rest + distance / Self.speed }
    /// The part of the time in which the text stands still.
    public var restShare: Double { Self.rest / duration }
    /// How long it takes the front edge to become soft when the text starts, and sharp again when it stops.
    public var softeningShare: Double { min(0.3 / duration, (1 - restShare) / 2) }
}
