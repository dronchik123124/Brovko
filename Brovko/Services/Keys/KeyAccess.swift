import AppKit
import ApplicationServices
import IOKit.hidsystem
import notify

/// The permission to take keys. macOS keeps it in the same list as the control of other apps.
enum KeyAccess: Sendable {
    case granted
    /// macOS 27.3 can let an app control other apps and still keep the keys away from it.
    case partial
    case missing

    /// Asks macOS anew every time and never shows a question. Takes half a millisecond, so not for every key.
    /// CGPreflightPostEventAccess would not do: after the first tap it repeats its old answer until the app quits.
    static var isGranted: Bool { IOHIDCheckAccess(kIOHIDRequestTypePostEvent) == kIOHIDAccessTypeGranted }

    static var current: KeyAccess {
        if isGranted { return .granted }
        // Older versions have no such half, there this answer is only late
        guard #available(macOS 27.3, *) else { return .missing }
        return AXIsProcessTrusted() ? .partial : .missing
    }

    /// Opens the right list on every version of macOS, although the list has three different names.
    static let settings = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")!

    /// Asking also puts the app into the list, so nobody has to look for it on the disk.
    /// - Returns: false when macOS shows no question of its own, and the settings have to be opened.
    @MainActor static func ask() -> Bool {
        if #available(macOS 27.3, *) {
            CGRequestPostEventAccess()
            return false
        }
        // The name of kAXTrustedCheckOptionPrompt, which Swift 6 does not let through
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        return true
    }
}

/// Notices within a second or two that the permission was given or taken away.
/// Has a queue of its own: when it is taken away, the main thread may be the last one to run.
final class KeyAccessWatcher: @unchecked Sendable {
    private static let pause = 1.5

    private let queue = DispatchQueue(label: "Brovko.keyAccess", qos: .userInitiated)
    private let changed: @Sendable (KeyAccess) -> Void
    private var token = NOTIFY_TOKEN_INVALID
    private var timer: (any DispatchSourceTimer)?
    private var last: KeyAccess?

    /// - Parameter changed: called on the queue of the watcher, the first time right after the start.
    init(changed: @escaping @Sendable (KeyAccess) -> Void) { self.changed = changed }

    func start() {
        queue.async { [self] in
            guard timer == nil else { return }
            // Nobody promises that this notification comes, so it only makes things quicker
            notify_register_dispatch("com.apple.tcc.access.changed", &token, queue) { [weak self] _ in self?.check() }
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now(), repeating: Self.pause, leeway: .milliseconds(200))
            timer.setEventHandler { [weak self] in self?.check() }
            timer.resume()
            self.timer = timer
        }
    }

    func stop() {
        queue.async { [self] in
            timer?.cancel()
            timer = nil
            if token != NOTIFY_TOKEN_INVALID { notify_cancel(token) }
            token = NOTIFY_TOKEN_INVALID
            last = nil
        }
    }

    private func check() {
        let access = KeyAccess.current
        guard access != last else { return }
        last = access
        changed(access)
    }
}
