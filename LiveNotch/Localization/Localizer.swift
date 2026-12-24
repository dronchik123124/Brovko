import LiveNotchCore
import Observation
import SwiftUI

/// The only place where a text resource becomes a string. Anything resolved elsewhere would stay
/// in the language the app was launched with after the person switches it.
@MainActor
@Observable
final class Localizer {
    private(set) var language: String
    private(set) var locale: Locale

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var regionChange: NSObjectProtocol?
    private static let systemKey = "AppleLanguages"

    init(choice: AppLanguage, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let language = choice.resolved(preferred: defaults.stringArray(forKey: Self.systemKey) ?? [])
        self.language = language
        locale = Self.locale(for: language)
        // The clock format and the region can change in System Settings while the app runs
        regionChange = NotificationCenter.default.addObserver(
            forName: NSLocale.currentLocaleDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshLocale() }
        }
    }

    private func refreshLocale() { locale = Self.locale(for: language) }

    func select(_ choice: AppLanguage) {
        // Our own list of languages hides the system one, so it has to go before "System" can be resolved
        defaults.removeObject(forKey: Self.systemKey)
        language = choice.resolved(preferred: defaults.stringArray(forKey: Self.systemKey) ?? [])
        locale = Self.locale(for: language)
        if choice != .system { defaults.set([language], forKey: Self.systemKey) }
    }

    func callAsFunction(_ resource: LocalizedStringResource) -> String {
        var copy = resource
        copy.locale = locale
        return String(localized: copy)
    }

    /// The chosen language with the region and the clock format of this Mac.
    private static func locale(for language: String) -> Locale {
        let current = Locale.autoupdatingCurrent
        var parts = Locale.Components(locale: current)
        parts.languageComponents = Locale.Language.Components(identifier: language)
        parts.languageComponents.region = current.region
        return Locale(components: parts)
    }
}

/// Text that follows the language chosen in the settings.
struct LText: View {
    @Environment(Localizer.self) private var localizer
    private let resource: LocalizedStringResource

    init(_ resource: LocalizedStringResource) {
        self.resource = resource
    }

    var body: some View {
        Text(verbatim: localizer(resource))
    }
}

extension View {
    /// Goes on the root of every hosting view.
    func localized(by localizer: Localizer) -> some View {
        modifier(LocalizedRoot(localizer: localizer))
    }
}

extension View {
    func accessibilityLabel(localized resource: LocalizedStringResource) -> some View {
        modifier(LocalizedLabel(resource: resource))
    }
}

private struct LocalizedLabel: ViewModifier {
    @Environment(Localizer.self) private var localizer
    let resource: LocalizedStringResource

    func body(content: Content) -> some View {
        content.accessibilityLabel(Text(verbatim: localizer(resource)))
    }
}

private struct LocalizedRoot: ViewModifier {
    let localizer: Localizer

    func body(content: Content) -> some View {
        content
            .environment(localizer)
            .environment(\.locale, localizer.locale)
    }
}
