import AppKit
import LiveNotchCore
import EventKit

struct CalendarInfo: Identifiable, Equatable, Sendable {
    var id: String
    var title: String
    var account: String
    var tint: CalendarEvent.Tint
}

/// Reads the calendars of macOS. Nothing is ever written there.
actor CalendarFeed {
    enum Access: Sendable {
        case allowed
        case denied
        case notAsked
    }

    private var store = EKEventStore()

    /// Never shows anything to the person.
    static var access: Access {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .allowed
        case .notDetermined, .writeOnly: .notAsked
        default: .denied
        }
    }

    /// Brings up the question of macOS. Only for the moment right after a click.
    static func ask() async {
        await withCheckedContinuation { continuation in
            EKEventStore().requestFullAccessToEvents { _, error in
                if let error { Log.calendar.error("calendar access: \(error.localizedDescription, privacy: .public)") }
                continuation.resume()
            }
        }
    }

    /// A store made before the permission stays empty.
    func startOver() { store = EKEventStore() }

    func calendars() -> [CalendarInfo] {
        store.calendars(for: .event)
            .filter { $0.type != .birthday }
            .map { CalendarInfo(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "", tint: Self.tint(of: $0)) }
            .sorted { ($0.account, $0.title) < ($1.account, $1.title) }
    }

    func events(from start: Date, to end: Date) -> [CalendarEvent] {
        store.events(matching: store.predicateForEvents(withStart: start, end: end, calendars: nil)).compactMap { event in
            guard !event.isAllDay, event.status != .canceled, !Self.isDeclined(event), let calendar = event.calendar else { return nil }
            return CalendarEvent(
                id: event.calendarItemIdentifier, title: event.title ?? "", start: event.startDate.timeIntervalSince1970,
                end: event.endDate.timeIntervalSince1970, calendar: calendar.calendarIdentifier, tint: Self.tint(of: calendar),
                link: JoinLink.find(in: [event.url?.absoluteString, event.location, event.notes])
            )
        }
    }

    private static func isDeclined(_ event: EKEvent) -> Bool {
        event.attendees?.first { $0.isCurrentUser }?.participantStatus == .declined
    }

    private static func tint(of calendar: EKCalendar) -> CalendarEvent.Tint {
        guard let color = calendar.color.usingColorSpace(.sRGB) else { return CalendarEvent.Tint(red: 0.2, green: 0.52, blue: 0.92) }
        return CalendarEvent.Tint(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }
}
