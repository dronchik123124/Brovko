import AppKit
import LiveNotchCore
import CoreAudio

/// Moves the bars by itself instead of the imitated tune. Every wave that can be seen takes part.
@MainActor
protocol WaveSource: AnyObject {
    func join(_ view: WaveView)
    func leave(_ view: WaveView)
}

/// Lets the bars follow the real sound while somebody looks at them, and leaves them to the imitated tune otherwise.
@available(macOS 14.4, *)
@MainActor
final class LiveWave: NSObject, WaveSource {
    var conditions = LiveWaveConditions() {
        didSet {
            guard conditions != oldValue else { return }
            if conditions.isEnabled != oldValue.isEnabled { isDeaf = false }
            update()
        }
    }

    var source: SoundSource? {
        didSet {
            guard source != oldValue else { return }
            isDeaf = false
            rebuild()
        }
    }

    /// Only zeros come although the player plays. Most likely there is no permission, but nobody can tell for sure:
    /// the player may be turned all the way down. So every new song, player or turn of the switch is a new try.
    private(set) var isDeaf = false {
        didSet { if isDeaf != oldValue { deafnessChanged(isDeaf) } }
    }
    var deafnessChanged: (Bool) -> Void = { _ in }

    private let views = NSHashTable<WaveView>.weakObjects()
    private let tap = ProcessTap()
    private var mailbox = WaveMailbox()
    private var processes: [AudioObjectID] = []
    private var isStarted = false
    /// Some sound has come since Live Notch started, so there is a permission.
    private var hasHeard = false
    /// Counted from here and not from the attempt: the question about the permission may stay on the screen
    /// for minutes, and that is not a refusal yet.
    private var openedAt: CFTimeInterval?
    /// Tells the answer to this start from the answer to an older one.
    private var attempt = 0
    private var link: CADisplayLink?
    private weak var linked: WaveView?
    private var listener: SoundSystemListener?
    private var device = AudioObjectID(kAudioObjectUnknown)
    /// Starts and stops wait for each other, or a slow start could finish after the stop that was meant for it.
    private var work: Task<Void, Never>?
    /// Apart from each other: a song that goes on after a pause calls off the stop, but not the look at a new device.
    private var stopping: Task<Void, Never>?
    private var looking: Task<Void, Never>?

    /// A pause this short is usually the way to the next track.
    private static let linger = 1.0
    /// CoreAudio reports several changes in a row when a device comes or goes.
    private static let calm = 0.3

    override init() {
        super.init()
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(slept), name: name, object: nil)
        }
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(woke), name: name, object: nil)
        }
        workspace.addObserver(self, selector: #selector(accessibilityChanged), name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        accessibilityChanged()
    }

    @objc private func slept() { conditions.isAwake = false }
    @objc private func woke() { conditions.isAwake = true }
    @objc private func accessibilityChanged() { conditions.reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    func join(_ view: WaveView) {
        guard !views.contains(view) else { return }
        views.add(view)
        conditions.isVisible = true
    }

    func leave(_ view: WaveView) {
        guard views.contains(view) else { return }
        views.remove(view)
        conditions.isVisible = views.anyObject != nil
        // The one that called for every frame is gone, another has to take over
        if view === linked, link != nil { run() }
    }

    /// For the moment when the person may have given the permission, and for the next song.
    func tryAgain() {
        guard isDeaf else { return }
        isDeaf = false
        rebuild()
    }

    private func update() {
        stopping?.cancel()
        if conditions.wantsSound {
            if !isStarted { rebuild() }
        } else if isStarted {
            stopRunning()
            // Out of sight the purple dot goes at once, but a pause may be over in a moment
            let mayGoOn = conditions.isEnabled && conditions.isVisible && conditions.isAwake
            if mayGoOn { stopping = after(Self.linger) { $0.close() } } else { close() }
        }
        if conditions.wantsSound, isStarted { run() }
    }

    private func rebuild() {
        guard conditions.wantsSound, !isDeaf, let source else { return close() }
        let found = source.processes(among: AudioProcesses.all()).map(\.object)
        watch()
        guard !found.isEmpty else { return close(keepsWatching: true) }
        processes = found
        isStarted = true
        openedAt = nil
        attempt += 1
        let mailbox = WaveMailbox(), attempt = attempt
        self.mailbox = mailbox
        enqueue { [weak self] tap in
            do {
                try await tap.start(found, mailbox: mailbox)
                await self?.opened(attempt)
            } catch {
                await self?.failed(attempt, error)
            }
        }
        run()
    }

    private func opened(_ attempt: Int) {
        if attempt == self.attempt, isStarted { openedAt = CACurrentMediaTime() }
    }

    private func failed(_ attempt: Int, _ error: any Error) {
        Log.media.notice("The sound cannot be heard: \(String(describing: error), privacy: .public)")
        guard attempt == self.attempt else { return }
        isDeaf = true
        close()
    }

    private func close(keepsWatching: Bool = false) {
        if !keepsWatching {
            listener?.stop()
            listener = nil
        }
        stopRunning()
        guard isStarted else { return }
        isStarted = false
        openedAt = nil
        processes = []
        enqueue { tap in await tap.stop() }
    }

    private func enqueue(_ job: @escaping @Sendable (ProcessTap) async -> Void) {
        let before = work, tap = tap
        work = Task {
            await before?.value
            await job(tap)
        }
    }

    /// Chrome starts its audio process late, and AirPods can appear in the middle of a song.
    private func watch() {
        device = Self.outputDevice
        guard listener == nil else { return }
        listener = SoundSystemListener([AudioProcesses.list, OutputDevice.defaultDevice]) { [weak self] isRestarted in
            // The tap is gone together with the old service, and the last heights would stay for good
            if isRestarted { self?.close(keepsWatching: true) }
            self?.lookSoon()
        }
    }

    private func lookSoon() {
        looking?.cancel()
        looking = after(Self.calm) { $0.rebuildIfNeeded() }
    }

    private static var outputDevice: AudioObjectID {
        AudioObject.system.value(OutputDevice.defaultDevice, like: AudioObjectID(0)) ?? 0
    }

    private func rebuildIfNeeded() {
        // After a pause it starts anew and finds the right device by itself
        guard conditions.wantsSound, let source else { return close() }
        let found = source.processes(among: AudioProcesses.all()).map(\.object)
        if found != processes || Self.outputDevice != device { rebuild() }
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (LiveWave) -> Void) -> Task<Void, Never> {
        Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(seconds))) != nil, !Task.isCancelled, let self else { return }
            action(self)
        }
    }

    /// More frames than the bars need would only cost energy.
    private func run() {
        link?.invalidate()
        link = nil
        linked = views.anyObject
        guard let linked else { return }
        let link = linked.displayLink(target: self, selector: #selector(tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stopRunning() {
        link?.invalidate()
        link = nil
        imitate()
    }

    private func imitate() {
        for view in views.allObjects { view.imitate() }
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard conditions.wantsSound, let openedAt else { return }
        let snapshot = mailbox.latest
        if snapshot.hasHeard { hasHeard = true }
        let verdict = LiveWaveVerdict(
            snapshot, sinceStart: CACurrentMediaTime() - openedAt, wasHeard: hasHeard, isOutputRunning: processes.contains(where: AudioProcesses.isPlaying)
        )
        switch verdict {
        case .waiting: imitate()
        case .nothing:
            isDeaf = true
            close()
        case .sound:
            let time = min(max(link.targetTimestamp - link.timestamp, 0), 0.1)
            for view in views.allObjects { view.follow(snapshot.levels, for: time) }
        }
    }
}
