import Foundation

public struct CalendarEvent: Equatable, Identifiable, Sendable {
    public struct Tint: Equatable, Sendable {
        public var red: Double
        public var green: Double
        public var blue: Double

        public init(red: Double, green: Double, blue: Double) {
            self.red = red
            self.green = green
            self.blue = blue
        }
    }

    /// Every day of a repeating event has the same identifier, only the start tells them apart.
    public struct ID: Hashable, Sendable {
        public var event: String
        public var start: Double
    }

    public var id: ID
    public var title: String
    public var end: Double
    public var calendar: String
    public var tint: Tint
    public var link: URL?

    /// Seconds since 1970, like the end.
    public var start: Double { id.start }

    public init(id: String, title: String, start: Double, end: Double, calendar: String, tint: Tint, link: URL? = nil) {
        self.id = ID(event: id, start: start)
        self.title = title
        self.end = end
        self.calendar = calendar
        self.tint = tint
        self.link = link
    }

    /// Whole minutes until the start, nil once it has begun. A clock that fires a moment early does not add a minute.
    public func minutesLeft(at time: Double) -> Int? {
        guard time < start else { return nil }
        return max(Int(((start - time) / 60 - 0.01).rounded(.up)), 1)
    }

    public enum Distance: Equatable, Sendable {
        case now
        case minutes(Int)
        case today
        case tomorrow
    }

    /// Up to an hour is counted in minutes. After that the time on the clock says more.
    public func distance(at time: Double, in calendar: Calendar = .current) -> Distance {
        guard let minutes = minutesLeft(at: time) else { return .now }
        if minutes <= 60 { return .minutes(minutes) }
        let isToday = calendar.isDate(Date(timeIntervalSince1970: start), inSameDayAs: Date(timeIntervalSince1970: time))
        return isToday ? .today : .tomorrow
    }
}

public struct CalendarNews: Equatable, Sendable {
    public enum Moment: Sendable {
        case soon
        case started
    }

    public var event: CalendarEvent
    public var moment: Moment

    public init(event: CalendarEvent, moment: Moment) {
        self.event = event
        self.moment = moment
    }
}
