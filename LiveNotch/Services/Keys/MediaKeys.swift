import AppKit
import LiveNotchCore
import Observation
import os

/// Keeps the media keys only while that is wanted, allowed and of any use.
@MainActor
@Observable
final class MediaKeys {
    private(set) var access = KeyAccess.remembered
    /// macOS did not let the tap work although the permission is there.
    private(set) var isFailed = false

    @ObservationIgnored var pressed: (@MainActor (MediaKeyPress) -> Void)?
    /// Hears about everything that goes through the tap. Only the debug panel sets it.
    @ObservationIgnored var seen: (@Sendable (MediaKeyTap.Sighting) -> Void)?

    private static let freshness = Duration.seconds(0.5)

    @ObservationIgnored private var wanted: Set<MediaKey> = []
    /// Shared with the queue of the watcher, which has to stop the tap without waiting for the main thread.
    @ObservationIgnored private let tap = OSAllocatedUnfairLock<MediaKeyTap?>(initialState: nil)
    @ObservationIgnored private var watcher: KeyAccessWatcher?
    @ObservationIgnored private var sight: SightWatcher?
    @ObservationIgnored private var hasAsked = false
    /// False while `access` may be out of date. Without permission even an attempt makes macOS ask its question.
    @ObservationIgnored private var isAccessFresh = false
    @ObservationIgnored private var lastRun = 0
    @ObservationIgnored private var returning: NSObjectProtocol?

    init() {
        // Nobody watches the permission while Live Notch is paused, but it can be given all the same
        returning = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.lookAgain() }
        }
    }

    private func lookAgain() {
        if let watcher { return watcher.look() }
        Task {
            let isGranted = await Task.detached { KeyAccess.isGrantedNow() }.value
            guard watcher == nil else { return }
            if isGranted { access = .granted } else if access == .granted { access = .missing }
        }
    }

    /// - Parameter isReplacing: the person wants our indicators instead of the ones from macOS.
    /// - Parameter keys: what can be taken right now. Empty when the devices have nothing to change.
    func take(_ keys: Set<MediaKey>, isReplacing: Bool) {
        wanted = keys
        if isReplacing, watcher == nil {
            isFailed = false
            isAccessFresh = false
            sight = SightWatcher { [weak self] _ in self?.update() }
            let watcher = KeyAccessWatcher { [weak self, tap] in
                tap.withLock(\.self)?.stop(.accessLost)
                DispatchQueue.main.async { self?.accessDoubted() }
            } answered: { [weak self] access in
                DispatchQueue.main.async { self?.accessAnswered(access) }
            }
            watcher.start()
            self.watcher = watcher
        } else if !isReplacing, let watcher {
            watcher.stop()
            self.watcher = nil
            sight?.stop()
            sight = nil
        }
        update()
    }

    /// The question of macOS comes only once. After that the way leads straight to its settings.
    func grant() {
        let isAnswerable = !hasAsked && KeyAccess.request()
        hasAsked = true
        if !isAnswerable { NSWorkspace.shared.open(KeyAccess.settings) }
        watcher?.expectAChange()
    }

    /// Once more after macOS refused.
    func retry() {
        isFailed = false
        update()
    }

    /// An answer from before the change may still have been on its way, and a tap started since then.
    private func accessDoubted() {
        isAccessFresh = false
        update()
    }

    private func accessAnswered(_ access: KeyAccess) {
        isAccessFresh = true
        if access != self.access {
            self.access = access
            isFailed = false
            Log.app.notice("Access to the keys: \(String(describing: access), privacy: .public)")
        }
        update()
    }

    private func update() {
        let shouldRun = !wanted.isEmpty && watcher != nil && isAccessFresh && access == .granted && !isFailed && sight?.sight.isClear == true
        if let running = tap.withLock(\.self) {
            running.claimed = shouldRun ? wanted : []
            if !shouldRun {
                tap.withLock { $0 = nil }
                running.stop()
            }
        } else if shouldRun {
            start()
        }
    }

    private func start() {
        lastRun += 1
        let run = MediaKeyTap { [weak self, lastRun] press in
            let time = ContinuousClock.now
            DispatchQueue.main.async { self?.handle(press, from: time, run: lastRun) }
        } seen: { [seen] sighting in
            seen?(sighting)
        } ended: { [weak self, lastRun] ending in
            DispatchQueue.main.async { self?.ended(ending, run: lastRun) }
        }
        run.claimed = wanted
        tap.withLock { $0 = run }
        run.start()
        Log.app.notice("Started to take media keys")
    }

    /// Presses that waited for too long are dropped: all of them at once would be a jump to the end.
    private func handle(_ press: MediaKeyPress, from time: ContinuousClock.Instant, run: Int) {
        if run == lastRun { tap.withLock(\.self)?.pressHandled() }
        if ContinuousClock.now - time < Self.freshness { pressed?(press) }
    }

    private func ended(_ ending: MediaKeyTap.Ending, run: Int) {
        Log.app.notice("Stopped to take media keys: \(String(describing: ending), privacy: .public)")
        // A late word from an old tap says nothing about the one that works now
        guard ending != .stopped, run == lastRun else { return }
        tap.withLock { $0 = nil }
        // The next answer of the watcher decides whether to start again
        isAccessFresh = false
        isFailed = ending != .accessLost
        watcher?.look()
    }
}
