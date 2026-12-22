import Foundation
import Testing
@testable import BrovkoCore

struct PreferencesTests {
    @Test func survivesSaving() {
        var preferences = Preferences()
        preferences.language = .ukrainian
        preferences.tuning.width = -4
        preferences.motion.preset = .bouncy
        preferences.hideInFullscreen = false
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
        preferences.swipeToCycle = false
        #expect(!preferences.rules.swipes.contains(.cycleActivity))
    }
}
