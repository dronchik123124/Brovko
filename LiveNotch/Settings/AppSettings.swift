import LiveNotchCore
import Foundation
import Observation

/// The saved preferences, shared by the island and the settings window.
@MainActor
@Observable
final class AppSettings {
    private static let key = "preferences"

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored let localizer: Localizer

    /// Lasts until the app quits: a forgotten pause should not outlive a restart.
    var isPaused = false

    var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            defaults.set(preferences.encoded(), forKey: Self.key)
            if preferences.language != oldValue.language { localizer.select(preferences.language) }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = Preferences.decoded(from: defaults.data(forKey: Self.key))
        preferences = saved
        localizer = Localizer(choice: saved.language, defaults: defaults)
    }
}
