import AppKit
import LiveNotchCore

/// Knows when somebody last touched this Mac, and tells about the next touch while anybody asks for it.
@MainActor
final class TouchWatch {
    var touched: () -> Void = {}

    /// Hears only the pointer, because the keys would need a permission. How long ago one was pressed is no secret.
    private lazy var monitor = EventMonitor([.mouseMoved, .scrollWheel, .leftMouseDown, .rightMouseDown]) { [unowned self] _ in
        // An app can move the pointer as well
        if secondsSinceLast < 1 { touched() }
    }

    func listen(_ shouldListen: Bool) { monitor.run(shouldListen) }

    var secondsSinceLast: Double {
        #if DEBUG
        if let absence { return absence }
        #endif
        // All the bits stand for any key or movement, there is no name for it in Swift
        return CGEventType(rawValue: ~0).map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) } ?? 0
    }

    #if DEBUG
    /// Seconds without a touch to believe in instead of the real ones.
    var absence: Double?
    #endif
}
