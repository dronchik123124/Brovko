import Foundation

public enum AppLanguage: String, CaseIterable, Codable, Sendable {
    case system
    case english = "en"
    case ukrainian = "uk"

    /// The code of a language the app really has.
    public func resolved(preferred: [String]) -> String {
        guard self == .system else { return rawValue }
        for language in preferred {
            if language.hasPrefix("uk") { return "uk" }
            if language.hasPrefix("en") { return "en" }
        }
        return "en"
    }
}

public enum DisplayChoice: String, CaseIterable, Codable, Sendable {
    case main
    case builtIn
    case pointer
    case all
}

/// Everything the person can change, in one value that is saved as a whole.
public struct Preferences: Codable, Equatable, Sendable {
    public var language = AppLanguage.system
    /// The introduction has been seen or closed.
    public var isIntroduced = false

    public var hideInFullscreen = true
    /// Only a video, not every app that fills the screen. News still come out, and a swipe brings the island back.
    public var hideInVideo = true
    public var hideInMissionControl = true
    public var hideWhileGaming = false
    public var hideFromScreenCapture = false
    public var forceDrawnNotch = false
    public var display = DisplayChoice.main

    public var contrastOutline = true
    public var hapticFeedback = true
    public var expandOnHover = false
    public var idle = IdleActivity.mostRecent

    public var naturalSwipes = true
    public var swipeToToggle = true
    public var swipeToCycle = true
    public var swipeToDismiss = true
    public var swipeToSkip = true

    public var tuning = NotchTuning()
    public var maximumWing = 40.0
    public var motion = MotionSettings()

    public var volume = IndicatorSettings(colors: .volume)
    public var brightness = IndicatorSettings(colors: .brightness)
    /// macOS has no way to replace this one, so it only watches.
    public var keyboardLight = true
    public var pushesAtTheLimit = true

    public var music = MusicSettings()
    public var agents = AgentSettings()
    public var battery = BatterySettings()
    public var devices = DeviceSettings()
    public var focus = FocusSettings()
    public var calendar = CalendarSettings()
    public var updates = UpdateSettings()

    public static let wingRange: ClosedRange<Double> = 30...60

    public init() {}

    public var rules: IslandRules {
        var rules = IslandRules()
        rules.expandOnHover = expandOnHover
        rules.idle = idle
        rules.swipes = []
        if swipeToToggle { rules.swipes.insert(.toggleOpen) }
        if swipeToCycle { rules.swipes.insert(.cycleActivity) }
        if swipeToDismiss { rules.swipes.insert(.dismissActivity) }
        if swipeToSkip { rules.swipes.insert(.skipMedia) }
        return rules
    }

    /// Both kinds of light share one look.
    public func indicator(_ kind: HUD.Kind) -> IndicatorSettings { kind == .volume ? volume : brightness }

    public func encoded() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)) ?? Data()
    }

    /// Reads saved settings from any version of the app. A missing or damaged value
    /// falls back to its default and never takes the others with it.
    public static func decoded(from data: Data?) -> Preferences {
        guard
            let data,
            let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let defaults = try? JSONSerialization.jsonObject(with: Preferences().encoded()) as? [String: Any]
        else { return Preferences() }

        var result = Preferences()
        _ = merge(saved, into: defaults) { attempt in
            guard
                let data = try? JSONSerialization.data(withJSONObject: attempt),
                let preferences = try? JSONDecoder().decode(Preferences.self, from: data)
            else { return false }
            result = preferences
            return true
        }
        result.clamp()
        return result
    }

    /// Takes over one value at a time, going into groups, and keeps only those that still make sense together.
    private static func merge(
        _ saved: [String: Any], into defaults: [String: Any], isValid: ([String: Any]) -> Bool
    ) -> [String: Any] {
        var merged = defaults
        for (key, value) in saved {
            guard let fallback = merged[key] else { continue }
            if let group = value as? [String: Any], let known = fallback as? [String: Any] {
                merged[key] = merge(group, into: known) { attempt in
                    var whole = merged
                    whole[key] = attempt
                    return isValid(whole)
                }
            } else {
                merged[key] = value
                if !isValid(merged) { merged[key] = fallback }
            }
        }
        return merged
    }

    /// The sliders cannot go past their ends, but a damaged file can, and a speed of zero would never finish moving.
    private mutating func clamp() {
        tuning.width = tuning.width.clamped(to: NotchTuning.range)
        tuning.height = tuning.height.clamped(to: NotchTuning.range)
        maximumWing = maximumWing.clamped(to: Self.wingRange)
        volume.clamp()
        brightness.clamp()
        music.clamp()
        agents.clamp()
        battery.clamp()
        devices.clamp()
        focus.clamp()
        calendar.clamp()
        for tuning in [\MotionTunings.hover, \.open, \.hud, \.edge] {
            motion.custom[keyPath: tuning].speed = motion.custom[keyPath: tuning].speed.clamped(to: MotionTuning.speedRange)
            motion.custom[keyPath: tuning].bounce = motion.custom[keyPath: tuning].bounce.clamped(to: MotionTuning.bounceRange)
        }
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self { min(max(self, range.lowerBound), range.upperBound) }
}
