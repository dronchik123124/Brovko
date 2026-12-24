import AppKit
import LiveNotchCore
import Observation

/// What the island and the settings show about the calendar.
@MainActor
@Observable
final class CalendarModel {
    @ObservationIgnored private let settings: AppSettings

    /// The event in the island.
    private(set) var shown: CalendarEvent?
    /// The events in the open card, the one from the island first.
    private(set) var listed: [CalendarEvent] = []
    /// The event whose call is worth joining now. Nobody needs the way into it hours before.
    private(set) var joinable: CalendarEvent.ID?
    var access = CalendarFeed.access
    var calendars: [CalendarInfo] = []

    @ObservationIgnored var grant: () -> Void = {}
    @ObservationIgnored var check: () -> Void = {}

    init(settings: AppSettings) { self.settings = settings }

    /// The last events stay while the island closes over them or the card turns to another page.
    func follow(_ watcher: CalendarWatcher) {
        if let event = watcher.shown, shown != event { shown = event }
        guard !watcher.listed.isEmpty else { return }
        if listed != watcher.listed { listed = watcher.listed }
        if joinable != watcher.shown?.id { joinable = watcher.shown?.id }
    }

    func title(of event: CalendarEvent, in localizer: Localizer) -> String {
        settings.preferences.calendar.showsTitles && !event.title.isEmpty ? event.title : localizer("Event")
    }

    func join(_ event: CalendarEvent) {
        if let link = event.link { NSWorkspace.shared.open(link) }
    }
}
