import AppKit
import LiveNotchCore
import EventKit

/// Connects the calendars of macOS and the island.
@MainActor
final class CalendarCenter {
    private static let settingsPage = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Calendars")
    private static let day = 86400.0
    /// The calendar says when it changes. This is only in case it did not.
    private static let slowLook = 3600.0
    /// Syncing brings many changes in a row.
    private static let calm = 0.5

    let model: CalendarModel

    private let settings: AppSettings
    private let notices: NoticeModel
    private let send: (IslandEvent) -> Void
    private let feed = CalendarFeed()
    private var watcher = CalendarWatcher()
    private var isInIsland = false
    private var isInCard = false
    /// An event store that was made without the permission stays empty after it.
    private var isStoreOld = false
    private var update: ObservedUpdate<CalendarSettings>?
    private var reading: Task<Void, Never>?
    private var nextLook: Task<Void, Never>?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    #if DEBUG
    /// Made-up events. With them the real calendar is not touched.
    var made: [CalendarEvent]? { didSet { refresh() } }
    #endif

    init(settings: AppSettings, notices: NoticeModel, send: @escaping (IslandEvent) -> Void) {
        self.settings = settings
        self.notices = notices
        self.send = send
        model = CalendarModel(settings: settings)
        model.grant = { [unowned self] in grant() }
        model.check = { [unowned self] in checkAccess() }
    }

    func start() {
        listen(.default, .EKEventStoreChanged) { $0.refresh(after: Self.calm) }
        listen(.default, .NSSystemClockDidChange) { $0.refresh() }
        listen(NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification) { $0.refresh() }
        update = ObservedUpdate { [settings] in settings.preferences.calendar } apply: { [unowned self] _ in refresh() }
    }

    func stop() {
        update = nil
        reading?.cancel()
        nextLook?.cancel()
        observers.forEach { $0.removeObserver($1) }
        observers = []
    }

    /// Shows a made-up event, because the day may be empty.
    func demonstrate(_ title: String) {
        let start = (Date.now.timeIntervalSince1970 / 60).rounded(.up) * 60 + 9 * 60
        show(CalendarNews(event: CalendarEvent(
            id: "example", title: title, start: start, end: start + 1800, calendar: "", tint: CalendarEvent.Tint(red: 0.2, green: 0.52, blue: 0.92)
        ), moment: .soon))
    }

    /// After a refusal macOS does not ask again, so there is only System Settings.
    private func grant() {
        guard CalendarFeed.access == .notAsked else {
            if CalendarFeed.access == .denied, let page = Self.settingsPage { NSWorkspace.shared.open(page) }
            return checkAccess()
        }
        Task {
            await CalendarFeed.ask()
            checkAccess()
        }
    }

    /// macOS does not tell when the person changes the permission.
    private func checkAccess() {
        if CalendarFeed.access != model.access || model.calendars.isEmpty { refresh() }
    }

    private var canRead: Bool {
        #if DEBUG
        if made != nil { return true }
        #endif
        return CalendarFeed.access == .allowed
    }

    private func refresh(after delay: Double = 0) {
        reading?.cancel()
        let access = CalendarFeed.access
        if model.access != access { model.access = access }
        guard settings.preferences.calendar.isOn else { return forget() }
        guard canRead else {
            forget()
            // The permission may still come, from System Settings and with nobody on our page
            return planLook()
        }
        reading = Task { [weak self] in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled, let self else { return }
            if isStoreOld {
                isStoreOld = false
                await feed.startOver()
            }
            let (events, calendars) = await read()
            guard !Task.isCancelled else { return }
            if model.calendars != calendars { model.calendars = calendars }
            apply(events)
        }
    }

    private func read() async -> ([CalendarEvent], [CalendarInfo]) {
        #if DEBUG
        if let made { return (made, [CalendarInfo(id: "made", title: "Work", account: "Made up", tint: CalendarEvent.Tint(red: 0.9, green: 0.4, blue: 0.2))]) }
        #endif
        // An event without a length lies in the past as soon as it starts, but it is still in the island
        let now = Date.now, start = now.addingTimeInterval(-settings.preferences.calendar.stay * 60)
        return (await feed.events(from: start, to: now.addingTimeInterval(Self.day)), await feed.calendars())
    }

    private func apply(_ events: [CalendarEvent]) {
        let wanted = settings.preferences.calendar
        let news = watcher.receive(events, at: time, settings: wanted)
        model.follow(watcher)
        setInCard(!watcher.listed.isEmpty)
        setInIsland(watcher.shown != nil)
        if let news {
            send(.activityChanged(.calendar))
            if settings.preferences.focus.allows(\.allowsCalendar, during: notices.focus) { show(news) }
        }
        planLook()
    }

    private func forget() {
        nextLook?.cancel()
        isStoreOld = true
        watcher = CalendarWatcher()
        setInCard(false)
        setInIsland(false)
    }

    private func setInIsland(_ isWanted: Bool) {
        guard isWanted != isInIsland else { return }
        isInIsland = isWanted
        send(isWanted ? .activityStarted(.calendar) : .activityEnded(.calendar))
    }

    private func setInCard(_ isWanted: Bool) {
        guard isWanted != isInCard else { return }
        isInCard = isWanted
        send(.contentChanged(.calendar, isThere: isWanted))
    }

    private func show(_ news: CalendarNews) {
        notices.event = news
        send(.overlay(.alert(.calendar), seconds: settings.preferences.calendar.duration))
    }

    private func planLook() {
        nextLook?.cancel()
        let moment = min(watcher.nextCheck ?? .infinity, time + Self.slowLook)
        nextLook = Task { [weak self] in
            guard let wait = self.map({ max(0, moment - $0.time) }) else { return }
            guard (try? await Task.sleep(for: .seconds(wait), tolerance: .seconds(0.2))) != nil, !Task.isCancelled else { return }
            self?.refresh()
        }
    }

    private var time: Double { Date.now.timeIntervalSince1970 }

    private func listen(_ center: NotificationCenter, _ name: Notification.Name, _ handle: @escaping @MainActor (CalendarCenter) -> Void) {
        observers.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self.map(handle) }
        }))
    }
}
