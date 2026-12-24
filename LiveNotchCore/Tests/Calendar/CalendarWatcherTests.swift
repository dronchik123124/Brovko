import Foundation
import Testing
@testable import LiveNotchCore

struct CalendarWatcherTests {
    private static let noon = 1_800_000_000.0

    private var watcher = CalendarWatcher()
    private var settings = CalendarSettings()

    init() { _ = watcher.receive([], at: Self.noon - 86400, settings: settings) }

    /// Times are minutes after noon.
    private func event(_ id: String, at start: Double, for length: Double = 60, in calendar: String = "work") -> CalendarEvent {
        CalendarEvent(
            id: id, title: id, start: Self.noon + start * 60, end: Self.noon + (start + length) * 60, calendar: calendar,
            tint: CalendarEvent.Tint(red: 1, green: 0, blue: 0)
        )
    }

    private mutating func see(_ events: [CalendarEvent], at minute: Double) -> CalendarNews? {
        watcher.receive(events, at: Self.noon + minute * 60, settings: settings)
    }

    private var nextMinute: Double? { watcher.nextCheck.map { ($0 - Self.noon) / 60 } }

    @Test mutating func anEventComesBeforeItsStartAndLeavesAfterIt() {
        let call = event("call", at: 0)
        #expect(see([call], at: -30) == nil)
        #expect(watcher.shown == nil)
        #expect(nextMinute == -15)
        #expect(see([call], at: -15) == CalendarNews(event: call, moment: .soon))
        #expect(watcher.shown == call)
        #expect(nextMinute == 0)
        #expect(see([call], at: -3) == nil)
        #expect(see([call], at: 0) == CalendarNews(event: call, moment: .started))
        #expect(nextMinute == 10)
        #expect(see([call], at: 9) == nil)
        #expect(watcher.shown == call)
        #expect(see([call], at: 10) == nil)
        #expect(watcher.shown == nil)
        #expect(nextMinute == 60)
    }

    @Test mutating func aShortEventLeavesWhenItEnds() {
        let call = event("call", at: 0, for: 5)
        _ = see([call], at: 4)
        #expect(watcher.shown == call)
        _ = see([call], at: 5)
        #expect(watcher.shown == nil)
        #expect(watcher.nextCheck == nil)
    }

    @Test mutating func theCloserStartWins() {
        let first = event("first", at: 0), second = event("second", at: 10)
        #expect(see([second, first], at: 0.5)?.event == first)
        // It has its own notice right after the first one
        #expect(see([second, first], at: 1)?.event == second)
        #expect(watcher.shown == first)
        #expect(watcher.listed.last == second)
        #expect(nextMinute == 5)
        _ = see([second, first], at: 5)
        #expect(watcher.shown == second)
        #expect(watcher.listed.count == 1)
    }

    @Test mutating func theNextEventIsAheadAndNotTooFar() {
        let now = event("now", at: 0), later = event("later", at: 300), tomorrow = event("tomorrow", at: 800)
        _ = see([now, tomorrow], at: 1)
        #expect(watcher.listed.count == 1)
        _ = see([now, later, tomorrow], at: 2)
        #expect(watcher.listed == [now, later])
        let twin = event("twin", at: 0)
        _ = see([now, twin], at: -5)
        #expect(Set(watcher.listed.map(\.title)) == ["now", "twin"])
    }

    @Test mutating func withoutAnEventInTheIslandTheListHasWhatIsAhead() {
        let going = event("going", at: -30, for: 120), first = event("first", at: 100), second = event("second", at: 200)
        _ = see([second, event("third", at: 300), first, going], at: 0)
        #expect(watcher.shown == nil)
        #expect(watcher.listed == [first, second])
        _ = see([event("tomorrow", at: 800)], at: 0)
        #expect(watcher.listed.isEmpty)
        #expect(nextMinute == 80)
    }

    @Test func farEventsAreNamedByTheDayAndNearOnesByTheMinutes() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        // 08:00 in UTC
        let call = event("call", at: 0)
        #expect(call.distance(at: Self.noon + 1, in: calendar) == .now)
        #expect(call.distance(at: Self.noon - 60 * 60, in: calendar) == .minutes(60))
        #expect(call.distance(at: Self.noon - 61 * 60, in: calendar) == .today)
        #expect(call.distance(at: Self.noon - 9 * 3600, in: calendar) == .tomorrow)
    }

    @Test mutating func aMovedEventIsNewsAgainAndARepeatIsNot() {
        #expect(see([event("call", at: 0)], at: -10)?.moment == .soon)
        #expect(see([], at: -9) == nil)
        #expect(see([event("call", at: 0)], at: -8) == nil)
        #expect(see([event("call", at: 5)], at: -7)?.moment == .soon)
    }

    @Test mutating func aStartMissedInSleepIsNotNews() {
        let call = event("call", at: 0)
        #expect(see([call], at: 3) == nil)
        #expect(watcher.shown == call)
    }

    @Test func whatIsNearAtTheLaunchOnlyAppears() {
        var watcher = CalendarWatcher()
        let call = event("call", at: 0), another = event("another", at: 5)
        #expect(watcher.receive([call, another], at: Self.noon - 60, settings: settings) == nil)
        #expect(watcher.shown == call)
        #expect(watcher.receive([call, another], at: Self.noon - 30, settings: settings) == nil)
        #expect(watcher.receive([call, another], at: Self.noon, settings: settings)?.moment == .started)
        #expect(watcher.receive([call, another], at: Self.noon + 10, settings: settings) == nil)
    }

    /// One meeting starts at the very moment when it is time to tell about the next one.
    @Test mutating func newsThatComeTogetherHaveTheirTurns() throws {
        let first = event("first", at: 0), second = event("second", at: 15)
        #expect(see([first, second], at: 0) == CalendarNews(event: first, moment: .started))
        // When the first one has left the screen
        let turn = try #require(nextMinute)
        #expect(turn * 60 > settings.duration && turn * 60 < settings.duration + 3)
        // Something else has changed in the calendar, and that is no reason to hurry
        #expect(see([first, second], at: turn / 2) == nil)
        #expect(nextMinute == turn)
        #expect(see([first, second], at: turn) == CalendarNews(event: second, moment: .soon))
        #expect(see([first, second], at: turn + 1) == nil)
        #expect(nextMinute == 7.5)
    }

    @Test mutating func meetingsWithOneStartAreToldOneAfterAnother() throws {
        let both = [event("a", at: 0), event("b", at: 0)]
        for (minute, moment) in [(-15.0, CalendarNews.Moment.soon), (0, .started)] {
            #expect(see(both, at: minute) == CalendarNews(event: both[0], moment: moment))
            let turn = try #require(nextMinute)
            #expect(see(both, at: turn) == CalendarNews(event: both[1], moment: moment))
            #expect(see(both, at: turn + 0.1) == nil)
        }
    }

    @Test mutating func aStartThatWaitsTooLongForItsTurnIsNotNews() {
        let both = [event("a", at: 0), event("b", at: 0)]
        #expect(see(both, at: 0) != nil)
        // The lid was closed right after the first one
        #expect(see(both, at: 2) == nil)
    }

    @Test mutating func newsThatNobodyWantsDoNotTakeThePlaceOfOthers() {
        settings.tellsStart = false
        let first = event("first", at: 0), second = event("second", at: 15)
        #expect(see([first, second], at: 0) == CalendarNews(event: second, moment: .soon))
        #expect(see([first, second], at: 0.5) == nil)
        settings.tellsSoon = false
        #expect(see([first, second, event("third", at: 16)], at: 1) == nil)
        #expect(nextMinute == 7.5)
    }

    /// People put reminders for themselves into the calendar this way.
    @Test mutating func anEventWithoutALengthStartsAndStaysLikeAnyOther() {
        let reminder = event("reminder", at: 0, for: 0)
        #expect(see([reminder], at: -15)?.moment == .soon)
        #expect(nextMinute == 0)
        #expect(see([reminder], at: 0) == CalendarNews(event: reminder, moment: .started))
        #expect(watcher.shown == reminder)
        #expect(nextMinute == 10)
        #expect(see([reminder], at: 9) == nil)
        #expect(watcher.shown == reminder)
        _ = see([reminder], at: 10)
        #expect(watcher.shown == nil)
        #expect(watcher.nextCheck == nil)
    }

    @Test mutating func aCalendarCanBeTurnedOff() {
        settings.skipped = ["home"]
        #expect(see([event("dinner", at: 0, in: "home")], at: -5) == nil)
        #expect(watcher.shown == nil)
        #expect(watcher.nextCheck == nil)
    }

    @Test func countsWholeMinutes() {
        let call = event("call", at: 0)
        #expect(call.minutesLeft(at: Self.noon - 720) == 12)
        #expect(call.minutesLeft(at: Self.noon - 720.5) == 12)
        #expect(call.minutesLeft(at: Self.noon - 719) == 12)
        #expect(call.minutesLeft(at: Self.noon - 661) == 12)
        #expect(call.minutesLeft(at: Self.noon - 660) == 11)
        #expect(call.minutesLeft(at: Self.noon - 1) == 1)
        #expect(call.minutesLeft(at: Self.noon) == nil)
    }
}
