import AppKit
import LiveNotchCore

/// Tells whether anybody can see the island at all. While nobody can, the keys belong to macOS.
@MainActor
final class SightWatcher {
    private(set) var sight = Sight()
    private let changed: @MainActor (Sight) -> Void
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    init(changed: @escaping @MainActor (Sight) -> Void) {
        self.changed = changed
        let workspace = NSWorkspace.shared.notificationCenter
        // The names about the lock and the screen saver are not documented, but they have not changed for many years
        let system = DistributedNotificationCenter.default()
        listen(workspace, NSWorkspace.screensDidSleepNotification) { $0.set(.darkDisplays, true) }
        listen(workspace, NSWorkspace.screensDidWakeNotification) { $0.set(.darkDisplays, false) }
        listen(workspace, NSWorkspace.willSleepNotification) { $0.set(.sleep, true) }
        listen(workspace, NSWorkspace.didWakeNotification) {
            $0.set(.sleep, false)
            $0.askTheSession()
        }
        listen(workspace, NSWorkspace.sessionDidResignActiveNotification) { $0.set(.anotherUser, true) }
        listen(workspace, NSWorkspace.sessionDidBecomeActiveNotification) { $0.askTheSession() }
        listen(system, Notification.Name("com.apple.screenIsLocked")) { $0.set(.locked, true) }
        listen(system, Notification.Name("com.apple.screenIsUnlocked")) {
            $0.change { $0.unlock() }
        }
        listen(system, Notification.Name("com.apple.screensaver.didstart")) { $0.set(.screenSaver, true) }
        listen(system, Notification.Name("com.apple.screensaver.didstop")) { $0.set(.screenSaver, false) }
        listen(system, Notification.Name("com.apple.screenLockUIIsShown")) { $0.change { $0.askPassword(true) } }
        listen(system, Notification.Name("com.apple.screenLockUIIsHidden")) { $0.change { $0.askPassword(false) } }
        askTheSession()
    }

    private func listen(_ center: NotificationCenter, _ name: Notification.Name, _ handle: @escaping @MainActor (SightWatcher) -> Void) {
        observers.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { handle(self) } }
        }))
    }

    func stop() {
        for (center, token) in observers { center.removeObserver(token) }
        observers = []
    }

    /// The session knows better than a chain of notifications, one of which can get lost.
    func askTheSession() {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        set(.anotherUser, session?[kCGSessionOnConsoleKey] as? Bool != true)
        set(.locked, session?["CGSSessionScreenIsLocked"] as? Bool == true)
    }

    private func set(_ obstacle: Sight.Obstacle, _ isThere: Bool) { change { $0.set(obstacle, isThere) } }

    private func change(_ change: (inout Sight) -> Void) {
        let old = sight
        change(&sight)
        if sight != old { changed(sight) }
    }
}
