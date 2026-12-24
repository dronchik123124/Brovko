import AppKit
import LiveNotchCore

/// Tells when Mission Control or the windows of one app are spread over the desktop. macOS hides usual windows
/// there by itself, but not one from a Space of our own.
@MainActor
final class MissionControlWatcher {
    var isOpen: Bool { watch.isOpen }

    private let changed: @MainActor () -> Void
    private let witness = Witness()
    private var watch: OverviewWatch
    private var occlusion: NSObjectProtocol?
    private var look: Task<Void, Never>?
    private var plannedLook: Double?

    init(changed: @escaping @MainActor () -> Void) {
        self.changed = changed
        watch = OverviewWatch(isWitnessHidden: !witness.isSeen)
        occlusion = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: witness, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.askTheWitness() } }
        for event in [WindowServerEvents.Event.frontChanged, .overviewBegan] {
            WindowServerEvents.hear(event) { [weak self] _ in self?.update { $0.hint(at: $1) } }
        }
        place()
        witness.orderFrontRegardless()
        // It may be open already
        update { $0.hint(at: $1) }
    }

    func stop() {
        for event in [WindowServerEvents.Event.frontChanged, .overviewBegan] { WindowServerEvents.hear(event, nil) }
        occlusion.map(NotificationCenter.default.removeObserver)
        look?.cancel()
        witness.close()
    }

    /// The witness stands at the top of the first screen, behind the camera or the island, where nothing covers it.
    func place() {
        guard let screen = NSScreen.screens.first?.frame else { return }
        witness.setFrameOrigin(NSPoint(x: screen.midX, y: screen.maxY - 2))
    }

    private func askTheWitness() {
        let isHidden = !witness.isSeen
        update { $0.witness(isHidden: isHidden, at: $1) }
    }

    private func update(_ change: (inout OverviewWatch, Double) -> Void) {
        let wasOpen = watch.isOpen
        change(&watch, CACurrentMediaTime())
        planLook()
        if watch.isOpen != wasOpen { changed() }
    }

    /// Away from the main thread, because the window server may be slow to answer just when the island moves.
    private func planLook() {
        guard watch.lookAt != plannedLook else { return }
        plannedLook = watch.lookAt
        look?.cancel()
        guard let time = plannedLook else { return }
        look = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(time - CACurrentMediaTime(), 0)))
            guard !Task.isCancelled else { return }
            let isThere = await Task.detached(priority: .userInitiated) { Self.isOverviewThere() }.value
            guard !Task.isCancelled, let self else { return }
            plannedLook = nil
            update { $0.look(finds: isThere, at: $1) }
        }
    }

    nonisolated private static func isOverviewThere() -> Bool {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[CFString: Any]] ?? []
        let windows = list.compactMap { window -> WindowGlance? in
            guard let owner = window[kCGWindowOwnerName] as? String, let layer = window[kCGWindowLayer] as? Int,
                  let bounds = window[kCGWindowBounds] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds)
            else { return nil }
            return WindowGlance(owner: owner, layer: layer, frame: frame)
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        CGGetActiveDisplayList(UInt32(displays.count), &displays, &count)
        return Overview.isOpen(windows, displays: displays.prefix(Int(count)).map(CGDisplayBounds))
    }
}

/// One clear point that nobody can see or click. It is a usual window for macOS, which hides it in Mission Control
/// and shows it again as soon as that begins to close.
private final class Witness: NSPanel {
    init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 1, height: 1), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = NSWindow.Level(NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    var isSeen: Bool { occlusionState.contains(.visible) }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
