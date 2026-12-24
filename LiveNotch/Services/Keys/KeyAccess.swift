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

    private static let question = "--key-access"
    private static let patience = DispatchTimeInterval.seconds(3)

    /// The first answer this process got. macOS repeats it until the process ends, even after the permission is gone.
    /// Does not know `partial`: a question about that would put the app into the list before anybody wanted it there.
    static var remembered: KeyAccess {
        IOHIDCheckAccess(kIOHIDRequestTypePostEvent) == kIOHIDAccessTypeGranted ? .granted : .missing
    }

    /// How things are right now. Takes about a tenth of a second, so not for the main thread.
    static func ask() -> KeyAccess {
        if isGrantedNow() { return .granted }
        // Older versions have no such half
        guard #available(macOS 27.3, *) else { return .missing }
        // Without permission the first call in every process counts as a change of the permissions and wakes up
        // the watcher. That is why it is made here and never in the copy.
        return AXIsProcessTrusted() ? .partial : .missing
    }

    /// The same without `partial`, and without a trace in the list of macOS.
    /// A second copy of the app asks for us, because a new process remembers nothing,
    /// and macOS answers it as if it was this one.
    /// - Returns: false also when there is no answer, because then it is safer to leave the keys alone.
    static func isGrantedNow() -> Bool {
        let copy = Process(), ended = DispatchSemaphore(value: 0)
        copy.executableURL = Bundle.main.executableURL
        copy.arguments = [question]
        copy.standardOutput = FileHandle.nullDevice
        copy.standardError = FileHandle.nullDevice
        copy.terminationHandler = { _ in ended.signal() }
        guard (try? copy.run()) != nil else { return false }
        guard ended.wait(timeout: .now() + patience) == .success else {
            copy.terminate()
            return false
        }
        return copy.terminationReason == .exit && copy.terminationStatus == EXIT_SUCCESS
    }

    /// Ends the process right here when it is only a copy that has to look at the permission.
    static func answerIfAsked() {
        guard CommandLine.arguments.dropFirst().first == question else { return }
        exit(remembered == .granted ? EXIT_SUCCESS : EXIT_FAILURE)
    }

    /// Opens the right list on every version of macOS, although the list has three different names.
    static let settings = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")!

    /// Asking also puts the app into the list, so nobody has to look for it on the disk.
    /// - Returns: false when macOS shows no question of its own, and the settings have to be opened.
    @MainActor static func request() -> Bool {
        if #available(macOS 27.3, *) {
            CGRequestPostEventAccess()
            return false
        }
        // The name of kAXTrustedCheckOptionPrompt, which Swift 6 does not let through
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        return true
    }
}

/// Notices that the permission was given or taken away.
/// Has a queue of its own: when it is taken away, the main thread may be the last one to run.
final class KeyAccessWatcher: @unchecked Sendable {
    private static let pause = 2.0
    /// How long to look closely after the person was sent to the settings.
    private static let attention = 120.0
    /// The shortest time between two looks. Every look starts a process, and changes can come in bursts.
    private static let breath = 1.0

    private let queue = DispatchQueue(label: "LiveNotch.keyAccess", qos: .userInitiated)
    private let alarmed: @Sendable () -> Void
    private let answered: @Sendable (KeyAccess) -> Void
    private var token = NOTIFY_TOKEN_INVALID
    private var timer: (any DispatchSourceTimer)?
    private var wasTrusted: Bool?
    private var attentiveUntil = DispatchTime.now()
    private var lastLook = DispatchTime.now()
    private var isLookPlanned = false

    /// Both are called on the queue of the watcher.
    /// - Parameter alarmed: something about the permissions of some app has changed. Who holds the keys must let go now.
    /// - Parameter answered: comes after every look, the first time soon after the start.
    init(alarmed: @escaping @Sendable () -> Void, answered: @escaping @Sendable (KeyAccess) -> Void) {
        self.alarmed = alarmed
        self.answered = answered
    }

    func start() {
        queue.async { [self] in
            guard timer == nil else { return }
            notify_register_dispatch("com.apple.tcc.access.changed", &token, queue) { [weak self] _ in self?.beAlarmed() }
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + Self.pause, repeating: Self.pause, leeway: .milliseconds(500))
            timer.setEventHandler { [weak self] in self?.glance() }
            timer.resume()
            self.timer = timer
            wasTrusted = AXIsProcessTrusted()
            lookNow()
        }
    }

    func stop() {
        queue.async { [self] in
            timer?.cancel()
            timer = nil
            if token != NOTIFY_TOKEN_INVALID { notify_cancel(token) }
            token = NOTIFY_TOKEN_INVALID
        }
    }

    func look() {
        queue.async { [self] in planLook() }
    }

    func expectAChange() {
        queue.async { [self] in attentiveUntil = .now() + Self.attention }
    }

    private func beAlarmed() {
        alarmed()
        planLook()
    }

    private func planLook() {
        guard !isLookPlanned else { return }
        isLookPlanned = true
        queue.asyncAfter(deadline: max(.now(), lastLook + Self.breath)) { [weak self] in
            guard let self else { return }
            isLookPlanned = false
            if timer != nil { lookNow() }
        }
    }

    private func lookNow() {
        answered(KeyAccess.ask())
        lastLook = .now()
    }

    /// Nobody promises that the notification comes. This costs next to nothing and hears of a change another way.
    private func glance() {
        let isTrusted = AXIsProcessTrusted()
        if isTrusted != wasTrusted {
            wasTrusted = isTrusted
            beAlarmed()
        } else if DispatchTime.now() < attentiveUntil {
            planLook()
        }
    }
}
