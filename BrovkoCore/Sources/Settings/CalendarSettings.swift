/// Which events come into the island and when. Off until the person turns it on, because macOS asks for a permission.
public struct CalendarSettings: Codable, Equatable, Sendable {
    public static let durationRange = BatterySettings.durationRange
    /// Minutes.
    public static let leadRange: ClosedRange<Double> = 5...60
    public static let stayRange: ClosedRange<Double> = 5...60

    public var isOn = false
    public var duration = 4.0
    public var lead = 15.0
    /// How long an event stays after it has started.
    public var stay = 10.0
    public var tellsSoon = true
    public var tellsStart = true
    public var showsTitles = true
    /// Calendars the person has turned off. A new calendar is shown.
    public var skipped: [String] = []

    public init() {}

    public func tells(_ news: CalendarNews) -> Bool { news.moment == .soon ? tellsSoon : tellsStart }

    mutating func clamp() {
        duration = duration.clamped(to: Self.durationRange)
        lead = lead.clamped(to: Self.leadRange)
        stay = stay.clamped(to: Self.stayRange)
    }
}
