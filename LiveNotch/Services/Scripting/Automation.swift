import AppKit
import CoreServices
import Observation

/// The permission to control another app, one for each app. macOS has no list of them,
/// it only answers about an app that is running.
@MainActor
@Observable
final class Automation {
    enum Access {
        case allowed
        case denied
        case notAsked
        /// The app is closed, so nobody can tell.
        case unknown
    }

    private var known: [String: Access] = [:]

    @ObservationIgnored private static let queue = DispatchQueue(label: "LiveNotch.automation", qos: .userInitiated, attributes: .concurrent)
    @ObservationIgnored private static let settings = URL(
        string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Automation"
    )

    func access(to app: String) -> Access { known[app] ?? .unknown }

    /// Never shows anything to the person.
    @discardableResult
    func check(_ app: String) async -> Access { await find(app, asks: false) }

    /// Brings up the question of macOS if it has not been answered yet. Only for the moment right after a click.
    func ask(_ app: String) async -> Access { await find(app, asks: true) }

    /// For the button in the settings. After a refusal macOS does not ask again, so there is only System Settings.
    func grant(_ app: String) {
        guard access(to: app) != .denied else { return openSettings() }
        Task { if await ask(app) == .denied { openSettings() } }
    }

    private func openSettings() {
        if let settings = Self.settings { NSWorkspace.shared.open(settings) }
    }

    private func find(_ app: String, asks: Bool) async -> Access {
        let answer = await withCheckedContinuation { continuation in
            // Blocks for as long as the question stays on the screen
            Self.queue.async { continuation.resume(returning: Self.read(app, asks: asks)) }
        }
        // What was found out while the app was open stays true after it is closed
        if answer != .unknown || known[app] == nil, known[app] != answer { known[app] = answer }
        return answer
    }

    private nonisolated static func read(_ app: String, asks: Bool) -> Access {
        guard let target = try? ScriptTarget(app: app), let address = target.address.aeDesc else { return .unknown }
        let status = AEDeterminePermissionToAutomateTarget(address, typeWildCard, typeWildCard, asks)
        switch Int(status) {
        case Int(noErr): return .allowed
        case Int(errAEEventNotPermitted): return .denied
        case Int(errAEEventWouldRequireUserConsent): return .notAsked
        case Int(procNotFound): return .unknown
        default:
            Log.media.notice("No answer about the permission: \(status)")
            return .unknown
        }
    }
}
