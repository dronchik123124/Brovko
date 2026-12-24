import AppKit
import LiveNotchCore

/// Keeps the player on the lock screen for as long as the lock screen is in sight.
/// A panel is made anew every time: after the screen saver macOS may never draw the old one again.
@MainActor
final class LockScreenCenter {
    /// How often to make sure that the Mac is still locked while the panel is on screen, in case nobody told us.
    private static let checkInterval = 2.0

    private let settings: AppSettings
    private let music: MusicModel
    private var sight: SightWatcher?
    private var update: ObservedUpdate<Wanted>?
    private var hasContent = false
    private var panel: LockPanel?
    private var check: Task<Void, Never>?
    private var occlusion: NSObjectProtocol?

    private struct Wanted {
        var isOn: Bool
        var hasContent: Bool
    }

    init(settings: AppSettings, music: MusicModel) {
        self.settings = settings
        self.music = music
    }

    func start() {
        update = ObservedUpdate { [settings, music] in
            Wanted(isOn: !settings.isPaused, hasContent: music.now != nil)
        } apply: { [unowned self] wanted in
            hasContent = wanted.hasContent
            watch(wanted.isOn)
            refresh()
        }
    }

    private func watch(_ isOn: Bool) {
        guard isOn != (sight != nil) else { return }
        sight?.stop()
        sight = isOn ? SightWatcher { [weak self] sight in
            Log.lockScreen.notice("In the way: \(sight.obstacles.map { "\($0)" }.sorted(), privacy: .public), password asked: \(sight.isPasswordAsked)")
            self?.refresh()
        } : nil
    }

    func stop() {
        update = nil
        watch(false)
        hide()
    }

    private func refresh() {
        if hasContent, sight?.sight.isOnLockScreen == true { show() } else { hide() }
    }

    private func show() {
        guard panel == nil, let screen = NSScreen.screens.first else { return }
        let panel = LockPanel(LockPlayer().environment(music).localized(by: settings.localizer), on: screen)
        occlusion = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main
        ) { [weak panel] _ in
            MainActor.assumeIsolated {
                Log.lockScreen.notice("The panel is seen: \(panel?.occlusionState.contains(.visible) == true)")
            }
        }
        guard panel.show() else { return removeObserver() }
        self.panel = panel
        check = Task { [weak self] in
            while (try? await Task.sleep(for: .seconds(Self.checkInterval))) != nil { self?.sight?.askTheSession() }
        }
    }

    private func hide() {
        guard let panel else { return }
        self.panel = nil
        check?.cancel()
        removeObserver()
        panel.remove()
    }

    private func removeObserver() {
        occlusion.map(NotificationCenter.default.removeObserver)
        occlusion = nil
    }

    #if DEBUG
    /// Shows the panel above the desktop for a moment, to try everything but the lock itself.
    func rehearse(seconds: Double) {
        show()
        check?.cancel()
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            refresh()
        }
    }
    #endif
}
