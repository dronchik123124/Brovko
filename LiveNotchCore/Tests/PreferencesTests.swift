import Foundation
import Testing
@testable import LiveNotchCore

struct PreferencesTests {
    @Test func newInstallsUseClaudeAndSavedCharactersStaySelected() {
        #expect(Preferences().agents.character == "claude")
        for name in ["dog", "custom"] {
            var settings = Preferences()
            settings.agents.character = name
            #expect(Preferences.decoded(from: settings.encoded()).agents.character == name)
        }
    }

    @Test func theDogIsFoundUnderItsOldName() {
        var settings = Preferences()
        settings.agents.character = "brovko"
        #expect(Preferences.decoded(from: settings.encoded()).agents.character == "dog")
    }

    @Test func survivesSaving() {
        var preferences = Preferences()
        preferences.language = .ukrainian
        preferences.tuning.width = -4
        preferences.motion.preset = .bouncy
        preferences.hideInFullscreen = false
        preferences.hideInVideo = false
        #expect(Preferences.decoded(from: preferences.encoded()) == preferences)
    }

    @Test func missingAndUnknownKeysAreFine() {
        let data = Data(#"{"expandOnHover": true, "somethingFromTheFuture": 5}"#.utf8)
        var expected = Preferences()
        expected.expandOnHover = true
        #expect(Preferences.decoded(from: data) == expected)
    }

    @Test func damagedValueDoesNotTakeTheOthersWithIt() {
        let data = Data(#"{"display": "moon", "expandOnHover": true, "tuning": "wide", "language": "uk"}"#.utf8)
        let preferences = Preferences.decoded(from: data)
        #expect(preferences.display == .main)
        #expect(preferences.tuning == NotchTuning())
        #expect(preferences.expandOnHover)
        #expect(preferences.language == .ukrainian)
    }

    @Test func aNewSettingInsideAGroupDoesNotResetTheGroup() {
        let data = Data(#"{"volume": {"duration": 3, "style": "stripes"}, "motion": {"preset": "custom", "custom": {"open": {"speed": 1.5}}}}"#.utf8)
        var expected = Preferences()
        expected.volume.duration = 3
        expected.motion.preset = .custom
        expected.motion.custom.open.speed = 1.5
        #expect(Preferences.decoded(from: data) == expected)
    }

    @Test(arguments: [#"{"devices": {"duration": 5}}"#, #"{"devices": {"duration": 5, "style": "hologram"}}"#])
    func devicesAreModelsUntilThePersonChoosesSymbols(text: String) {
        var preferences = Preferences.decoded(from: Data(text.utf8))
        #expect(preferences.devices.style == .model)
        #expect(preferences.devices.duration == 5)
        preferences.devices.style = .symbol
        #expect(Preferences.decoded(from: preferences.encoded()).devices.style == .symbol)
    }

    @Test func indicatorsKeepWithinTheirRanges() {
        var broken = Preferences()
        broken.volume.duration = 600
        broken.brightness.duration = -1
        broken.volume.colors.single = BarColor(red: 7, green: -2, blue: 0.5)
        broken.volume.colors.start = BarColor(red: -1, green: 3, blue: 1)
        broken.volume.colors.end = BarColor(red: 1, green: 9, blue: -9)
        let preferences = Preferences.decoded(from: broken.encoded())
        #expect(preferences.volume.duration == IndicatorSettings.durationRange.upperBound)
        #expect(preferences.brightness.duration == IndicatorSettings.durationRange.lowerBound)
        #expect(preferences.volume.colors.single == BarColor(red: 1, green: 0, blue: 0.5))
        #expect(preferences.volume.colors.start == BarColor(red: 0, green: 1, blue: 1))
        #expect(preferences.volume.colors.end == BarColor(red: 1, green: 1, blue: 0))
    }

    @Test func nothingIsTakenFromTheSystemUntilThePersonAsks() {
        #expect(!Preferences().music.hearsSound)
        #expect(!Preferences().volume.replacesSystem)
        #expect(!Preferences().brightness.replacesSystem)
    }

    @Test func numbersOutOfRangeComeBackIntoIt() {
        var broken = Preferences()
        broken.maximumWing = 5000
        broken.music.idleDuration = 0
        broken.music.peekDuration = 90
        broken.agents.stay = 0
        broken.agents.idleDuration = 0
        broken.battery.lowLevel = 400
        broken.devices.duration = 0
        broken.tuning = NotchTuning(width: -900, height: 900)
        broken.motion = MotionSettings(preset: .custom)
        broken.motion.custom.open = MotionTuning(speed: 0, bounce: 7)
        let preferences = Preferences.decoded(from: broken.encoded())
        #expect(preferences.maximumWing == Preferences.wingRange.upperBound)
        #expect(preferences.music.idleDuration == MusicSettings.idleRange.lowerBound)
        #expect(preferences.music.peekDuration == MusicSettings.peekRange.upperBound)
        #expect(preferences.agents.stay == AgentSettings.stayRange.lowerBound)
        #expect(preferences.agents.idleDuration == AgentSettings.idleRange.lowerBound)
        #expect(preferences.battery.lowLevel == BatterySettings.lowRange.upperBound)
        #expect(preferences.devices.duration == DeviceSettings.durationRange.lowerBound)
        #expect(preferences.tuning == NotchTuning(width: -20, height: 20))
        #expect(preferences.motion.custom.open == MotionTuning(speed: 0.5, bounce: 0.6))
        #expect(preferences.motion.custom.hover == MotionPreset.standard.tunings.hover)
    }

    @Test(arguments: ["", "[]", "not json"])
    func damagedFileGivesDefaults(text: String) {
        #expect(Preferences.decoded(from: Data(text.utf8)) == Preferences())
        #expect(Preferences.decoded(from: nil) == Preferences())
    }

    @Test(arguments: [
        (AppLanguage.system, ["uk-UA", "en-US"], "uk"),
        (.system, ["en-US", "uk-UA"], "en"),
        (.system, ["de-DE", "uk-UA", "en-US"], "uk"),
        (.system, ["de-DE", "pl-PL"], "en"),
        (.english, ["uk-UA"], "en"),
        (.ukrainian, ["en-US"], "uk"),
    ])
    func languageFollowsTheSystemUnlessChosen(language: AppLanguage, preferred: [String], expected: String) {
        #expect(language.resolved(preferred: preferred) == expected)
    }

    @Test func swipeSwitchesBecomeRules() {
        var preferences = Preferences()
        #expect(preferences.rules.swipes == Set(IslandRules.Swipe.allCases))
        #expect(preferences.rules.idle == .mostRecent)
        preferences.idle = .duo
        #expect(preferences.rules.idle == .duo)
        preferences.swipeToCycle = false
        #expect(!preferences.rules.swipes.contains(.cycleActivity))
        preferences.swipeToSkip = false
        #expect(preferences.rules.swipes == [.toggleOpen, .dismissActivity])
    }
}
