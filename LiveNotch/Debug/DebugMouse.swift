#if DEBUG
import AppKit

/// Clicks inside our own windows without touching the real pointer, on any desktop.
@MainActor
enum DebugMouse {
    /// - Parameter place: "window", "sheet" or "popover". The point is counted from its top left corner.
    static func click(_ place: String, at point: CGPoint) {
        let titled = NSApp.windows.filter { $0.isVisible && $0.styleMask.contains(.titled) }
        let window: NSWindow? = switch place {
        case "sheet": titled.compactMap(\.attachedSheet).first
        case "popover": NSApp.windows.first { $0.isVisible && $0.className.contains("Popover") }
        default: titled.first { $0.sheetParent == nil }
        }
        guard let window else { return Log.app.error("No \(place, privacy: .public) to click in") }
        Task {
            send(.mouseMoved, at: point, to: window)
            send(.leftMouseDown, at: point, to: window)
            try? await Task.sleep(for: .milliseconds(60))
            send(.leftMouseUp, at: point, to: window)
        }
    }

    private static func send(_ type: NSEvent.EventType, at point: CGPoint, to window: NSWindow) {
        let event = NSEvent.mouseEvent(
            with: type, location: CGPoint(x: point.x, y: window.frame.height - point.y), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
            pressure: type == .leftMouseDown ? 1 : 0
        )
        if let event { window.sendEvent(event) }
    }
}
#endif
