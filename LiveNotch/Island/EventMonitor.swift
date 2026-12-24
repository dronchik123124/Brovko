import AppKit

/// Hears events of other apps and of this one. Mouse events need no permission.
@MainActor
final class EventMonitor {
    private let mask: NSEvent.EventTypeMask
    private let handle: @MainActor (NSEvent) -> Void
    private var monitors: [Any] = []

    var isRunning: Bool { !monitors.isEmpty }

    init(_ mask: NSEvent.EventTypeMask, handle: @escaping @MainActor (NSEvent) -> Void) {
        self.mask = mask
        self.handle = handle
    }

    func run(_ shouldRun: Bool) {
        guard shouldRun != isRunning else { return }
        guard shouldRun else {
            monitors.forEach(NSEvent.removeMonitor)
            monitors = []
            return
        }
        let handle = handle
        let others = NSEvent.addGlobalMonitorForEvents(matching: mask) { event in
            MainActor.assumeIsolated { handle(event) }
        }
        let own = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            // One monitor may remove another while both wait for the same event, and AppKit calls the removed one anyway
            MainActor.assumeIsolated { if self?.isRunning == true { handle(event) } }
            return event
        }
        monitors = [others, own].compactMap(\.self)
    }
}
