import Testing
@testable import LiveNotchCore

struct FocusWatcherTests {
    private static let work = FocusMode(kind: .work)
    private static let sleep = FocusMode(kind: .sleep, name: "Night")

    @Test func tellsWhenAFocusTurnsOnAndOff() {
        var watcher = FocusWatcher()
        watcher.begin(with: nil)
        #expect(watcher.receive(Self.work, at: 0) == FocusNews(mode: Self.work, isOn: true))
        #expect(watcher.receive(nil, at: 10) == nil)
        #expect(watcher.nextCheck == 11)
        #expect(watcher.check(at: 10.5) == nil)
        #expect(watcher.check(at: 11) == FocusNews(mode: Self.work, isOn: false))
        #expect(watcher.mode == nil)
        #expect(watcher.nextCheck == nil)
    }

    @Test func anotherFocusIsOnePieceOfNews() {
        var watcher = FocusWatcher()
        _ = watcher.receive(Self.work, at: 0)
        #expect(watcher.receive(nil, at: 10) == nil)
        #expect(watcher.receive(Self.sleep, at: 10.2) == FocusNews(mode: Self.sleep, isOn: true))
        #expect(watcher.nextCheck == nil)
        #expect(watcher.check(at: 20) == nil)
        #expect(watcher.mode == Self.sleep)
    }

    @Test func repeatsAreNotNews() {
        var watcher = FocusWatcher()
        _ = watcher.receive(Self.work, at: 0)
        #expect(watcher.receive(Self.work, at: 1) == nil)
        #expect(watcher.receive(nil, at: 5) == nil)
        #expect(watcher.receive(Self.work, at: 5.3) == nil)
        #expect(watcher.check(at: 9) == nil)
        #expect(watcher.receive(nil, at: 10) == nil)
        #expect(watcher.receive(nil, at: 10.9) == nil)
        #expect(watcher.nextCheck == 11)
    }

    @Test func whatWasOnBeforeTheStartIsNotNews() {
        var watcher = FocusWatcher()
        watcher.begin(with: Self.work)
        #expect(watcher.mode == Self.work)
        #expect(watcher.receive(Self.work, at: 1) == nil)
        #expect(watcher.receive(nil, at: 2) == nil)
        #expect(watcher.check(at: 3) == FocusNews(mode: Self.work, isOn: false))
    }

    @Test func aLateAnswerAboutTheStartDoesNotUndoNews() {
        var watcher = FocusWatcher()
        _ = watcher.receive(Self.sleep, at: 0)
        watcher.begin(with: nil)
        #expect(watcher.mode == Self.sleep)
    }

    @Test func anEmptyFilterMeansNoFocus() {
        #expect(FocusMode(filter: nil, name: nil) == nil)
        #expect(FocusMode(filter: nil, name: " \n") == nil)
        #expect(FocusMode(filter: nil, name: " Deep  work\n") == FocusMode(kind: .other, name: "Deep work"))
        #expect(FocusMode(filter: .work, name: "") == Self.work)
    }

    @Test func settingsDecideWhatIsToldAndWhatIsHeld() {
        var settings = FocusSettings()
        let news = FocusNews(mode: Self.sleep, isOn: true)
        #expect(settings.tells(news))
        #expect(!settings.sounds(news))
        settings.soundsSleep = true
        #expect(settings.sounds(news))
        #expect(!settings.sounds(FocusNews(mode: Self.sleep, isOn: false)))
        #expect(!settings.sounds(FocusNews(mode: Self.work, isOn: true)))

        settings.allowsBattery = false
        #expect(!settings.allows(\.allowsBattery, during: Self.work))
        #expect(settings.allows(\.allowsDevices, during: Self.work))
        #expect(settings.allows(\.allowsBattery, during: nil))
        settings.isOn = false
        #expect(settings.allows(\.allowsBattery, during: Self.work))
        #expect(!settings.tells(news))
        #expect(!settings.sounds(news))
    }
}
