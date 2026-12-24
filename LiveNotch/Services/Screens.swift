import AppKit
import LiveNotchCore

extension NSScreen {
    var displayID: CGDirectDisplayID {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
    }

    var isBuiltIn: Bool { CGDisplayIsBuiltin(displayID) != 0 }

    var metrics: ScreenMetrics {
        let above = CGPoint(x: frame.midX, y: frame.maxY + 1)
        return ScreenMetrics(
            frame: frame,
            topInset: safeAreaInsets.top,
            leftOfNotch: auxiliaryTopLeftArea,
            rightOfNotch: auxiliaryTopRightArea,
            menuBarHeight: frame.maxY - visibleFrame.maxY,
            scale: backingScaleFactor,
            hasScreenAbove: NSScreen.screens.contains { $0.frame.contains(above) }
        )
    }

    /// The first screen is the one with the menu bar, while `main` follows the active window.
    @MainActor static func chosen(by choice: DisplayChoice) -> [NSScreen] {
        let first = screens.first.map { [$0] } ?? []
        switch choice {
        case .main: return first
        case .builtIn: return screens.first(where: \.isBuiltIn).map { [$0] } ?? first
        case .pointer: return screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }.map { [$0] } ?? first
        case .all: return screens
        }
    }
}

/// Tells when displays came, went or woke up. macOS announces one change in several steps,
/// so the answer comes only after things calm down.
@MainActor
final class ScreenWatcher {
    private let screensChanged: @MainActor () -> Void
    private let screensVanished: @MainActor () -> Void
    private var pending: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []
    private var known = Layout.current

    private struct Layout: Equatable {
        var displays: [CGDirectDisplayID]
        var metrics: [ScreenMetrics]

        @MainActor static var current: Layout {
            Layout(displays: NSScreen.screens.map(\.displayID), metrics: NSScreen.screens.map(\.metrics))
        }
    }

    init(vanished: @escaping @MainActor () -> Void, changed: @escaping @MainActor () -> Void) {
        screensVanished = vanished
        screensChanged = changed
        let workspace = NSWorkspace.shared.notificationCenter
        listen(.default, NSApplication.didChangeScreenParametersNotification) { watcher in
            // A display that shows HDR sends this more than a hundred times a second with nothing in it for us
            let layout = Layout.current
            guard layout != watcher.known else { return }
            watcher.known = layout
            watcher.schedule()
        }
        listen(workspace, NSWorkspace.screensDidWakeNotification)
        listen(workspace, NSWorkspace.didWakeNotification)
        listen(workspace, NSWorkspace.sessionDidBecomeActiveNotification)
    }

    private func listen(
        _ center: NotificationCenter, _ name: Notification.Name, handle: @escaping @MainActor (ScreenWatcher) -> Void = { $0.schedule() }
    ) {
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self { handle(self) } }
        })
    }

    private func schedule() {
        screensVanished()
        pending?.cancel()
        pending = Task { [weak self] in
            guard (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
            self?.screensChanged()
        }
    }
}
