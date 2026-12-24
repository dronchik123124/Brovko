import AppKit
import LiveNotchCore

/// Holds the islands in a Space of their own. In a usual one a window belongs to the desktops: it slides away with
/// them, comes back only after they stop, and moves aside with everything else when the desktop is shown.
@MainActor
final class IslandSpace {
    /// macOS is moving something in Spaces of its own right now.
    var isPassed: Bool { lift.isPassing }
    var isOutranked: Bool { lift.isOutranked }
    var passingChanged: (() -> Void)?
    var hidesInMissionControl = false {
        didSet { change { $0.hidesInMissionControl = hidesInMissionControl } }
    }

    private var space: OwnSpace
    private let probe = SpaceProbe()
    private let windows = NSHashTable<NSWindow>.weakObjects()
    private var lift = SpaceLift()
    private var landing: Task<Void, Never>?

    /// Nil when this macOS does not let us have one. The islands live as usual windows then.
    init?() {
        #if DEBUG
        // Shows how the island lives without it: "-usualSpace YES"
        if UserDefaults.standard.bool(forKey: "usualSpace") { return nil }
        #endif
        guard let space = OwnSpace(level: SpaceLift.rest) else { return nil }
        self.space = space
        WindowServerEvents.hear(.spaceMade) { [weak self] id in
            guard let self, let probe, id != self.space.id else { return }
            change { $0.appeared(id, kind: probe.kind(of: id), level: probe.level(of: id), name: probe.name(of: id)) }
        }
        WindowServerEvents.hear(.spaceGone) { [weak self] id in self?.change { $0.vanished(id) } }
    }

    /// Has to be repeated every time the window comes in.
    func take(_ window: NSWindow) {
        windows.add(window)
        space.take(window)
    }

    /// After the screen saver macOS may never draw an old Space again, so the islands move to a new one.
    func renew() {
        guard let fresh = OwnSpace(level: lift.level) else { return }
        let old = space
        space = fresh
        for window in windows.allObjects where window.isVisible { fresh.take(window) }
        old.close()
    }

    private func change(_ change: (inout SpaceLift) -> Void) {
        let old = lift
        change(&lift)
        // Even the same level again could change which Space is in front
        if lift.level != old.level { space.level = lift.level }
        guard lift.isPassing || old.isPassing, lift != old else { return }
        passingChanged?()
        landing?.cancel()
        guard lift.isPassing else { return }
        landing = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(SpaceLift.limit))) != nil else { return }
            self?.change { $0.settle() }
        }
    }
}
