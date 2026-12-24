/// Decides which event is in the island and when to tell about it.
public struct CalendarWatcher: Sendable {
    /// A Mac that wakes up later than this does not say that a meeting has just started.
    static let freshness = 60.0
    /// The card names only events that are not too far away.
    static let horizon = 12 * 3600.0
    static let listLength = 2
    /// Between two notices, so that nobody takes the second one for the first.
    static let pause = 1.0

    public private(set) var shown: CalendarEvent?
    /// What the open card tells about: the event of the island, then those that are still ahead.
    public private(set) var listed: [CalendarEvent] = []
    /// When the answer may change even if the calendar does not.
    public private(set) var nextCheck: Double?

    private var told: Set<Told> = []
    /// When the last notice came.
    private var toldAt = -Double.infinity
    private var hasBegun = false

    private struct Told: Hashable, Sendable {
        var event: CalendarEvent.ID
        var moment: CalendarNews.Moment

        init(_ news: CalendarNews) {
            event = news.event.id
            moment = news.moment
        }
    }

    public init() {}

    public mutating func receive(_ all: [CalendarEvent], at time: Double, settings: CalendarSettings) -> CalendarNews? {
        let lead = settings.lead * 60, stay = settings.stay * 60
        // An event without a length is a reminder. By its end it would be over at the very moment it starts
        func end(of event: CalendarEvent) -> Double { event.end > event.start ? event.end : event.start + stay }
        let events = all
            .filter { end(of: $0) > time && !settings.skipped.contains($0.calendar) }
            .sorted { ($0.start, $0.end, $0.id.event) < ($1.start, $1.end, $1.id.event) }

        let near = events.filter { $0.start - lead <= time && time < min(end(of: $0), $0.start + stay) }
        // Of two meetings the one with the closer start matters more, and of two equal ones the one that is still ahead
        shown = near.min { (abs($0.start - time), -$0.start) < (abs($1.start - time), -$1.start) }
        let ahead = events.filter { $0.id != shown?.id && $0.start >= max(shown?.start ?? time, time) && $0.start - time < Self.horizon }
        listed = Array(((shown.map { [$0] } ?? []) + ahead).prefix(Self.listLength))

        let starts = Set(events.map(\.start)).sorted()
        let middles = zip(starts, starts.dropFirst()).map { ($0 + $1) / 2 }
        let moments = events.flatMap { [$0.start - Self.horizon, $0.start - lead, $0.start, $0.start + stay, end(of: $0)] } + middles
        nextCheck = moments.filter { $0 > time }.min()
        return news(in: events, at: time, settings: settings)
    }

    private mutating func news(in events: [CalendarEvent], at time: Double, settings: CalendarSettings) -> CalendarNews? {
        let started = events.filter { $0.start <= time && time < $0.start + Self.freshness }
        let soon = events.filter { $0.start - settings.lead * 60 <= time && time < $0.start }
        let news = (started.map { CalendarNews(event: $0, moment: .started) } + soon.map { CalendarNews(event: $0, moment: .soon) })
            .filter { !told.contains(Told($0)) }
        told = told.filter { $0.event.start > time - 86400 }
        // What is already near when Live Notch starts only appears, without a notice
        guard hasBegun else {
            hasBegun = true
            told.formUnion(news.map(Told.init))
            return nil
        }
        let wanted = news.filter(settings.tells)
        guard let first = wanted.first else { return nil }
        // There is room for one notice at a time, and the others are still news when it has gone
        let room = settings.duration + Self.pause
        let isTaken = (0..<room).contains(time - toldAt)
        if !isTaken {
            told.insert(Told(first))
            toldAt = time
        }
        if isTaken || wanted.count > 1 { nextCheck = min(nextCheck ?? .infinity, toldAt + room) }
        return isTaken ? nil : first
    }
}
