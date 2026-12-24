import AppKit
import LiveNotchCore

/// Connects headphones, keyboards and mice with the island.
@MainActor
final class DeviceCenter {
    /// The number of a new device appears a moment after the device, and the registry does not tell when.
    private static let secondLooks = [2.0, 6.0]
    /// Mice from other companies are only in the registry. Reading it does not disturb the device.
    private static let slowLook = 600.0

    private let settings: AppSettings
    private let model: NoticeModel
    private let send: (IslandEvent) -> Void
    private let sound = SoundDevices()
    private let input = InputDevices()
    private let batteries = BatteryList()

    private var watcher = DeviceWatcher()
    private var nextCheck: Task<Void, Never>?
    private var looks: Task<Void, Never>?
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []

    init(settings: AppSettings, model: NoticeModel, send: @escaping (IslandEvent) -> Void) {
        self.settings = settings
        self.model = model
        self.send = send
    }

    func start() {
        sound.changed = { [unowned self] in receive(SoundDevices.all, from: .sound) }
        input.changed = { [unowned self] in receive(InputDevices.all, from: .input) }
        batteries.changed = { [unowned self] in receive(BatteryList.all, from: .power) }
        sound.start()
        input.start()
        batteries.start()
        sound.changed()
        input.changed()
        batteries.changed()

        listen(NSWorkspace.willSleepNotification) { $0.watcher.fallAsleep() }
        listen(NSWorkspace.didWakeNotification) { $0.watcher.wakeUp(at: $0.time) }
        let timer = Timer(timeInterval: Self.slowLook, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.lookAgain() }
        }
        timer.tolerance = Self.slowLook / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        sound.stop()
        input.stop()
        batteries.stop()
        nextCheck?.cancel()
        looks?.cancel()
        timer?.invalidate()
        observers.forEach(NSWorkspace.shared.notificationCenter.removeObserver)
        observers = []
    }

    func receive(_ sightings: [DeviceSighting], from source: DeviceSource) {
        let before = Set(watcher.devices.map(\.id))
        report(watcher.receive(sightings, from: source, at: time, settings: settings.preferences.devices))
        if watcher.devices.contains(where: { $0.charge.isEmpty && !before.contains($0.id) }) { lookSoon() }
    }

    /// Shows made-up headphones, because the person may have none at hand.
    func demonstrate(_ name: String) {
        show(.connected(Device(id: "example", name: name, kind: .airPodsPro, charge: DeviceCharge(left: 82, right: 78))))
    }

    #if DEBUG
    /// Leaves out the real devices, or they would take the made-up ones away again.
    func ignoreRealDevices() {
        for source in [\DeviceCenter.sound.changed, \.input.changed, \.batteries.changed] { self[keyPath: source] = {} }
    }
    #endif

    private func report(_ news: DeviceNews?) {
        if let news {
            if settings.preferences.focus.allows(\.allowsDevices, during: model.focus) {
                show(news)
                if case .low = news, settings.preferences.devices.soundsLow, !settings.isPaused { NoticeSound.play() }
            }
        } else if let shown = model.device?.device, let device = watcher.devices.first(where: { $0.id == shown.id }), device != shown {
            model.update(device)
        }
        planCheck()
    }

    private func show(_ news: DeviceNews) {
        let wanted = settings.preferences.devices
        model.lowDevice = wanted.lowLevel
        model.tell(news)
        send(.overlay(.alert(.device), seconds: wanted.duration))
    }

    private func planCheck() {
        nextCheck?.cancel()
        guard let moment = watcher.nextCheck else { return }
        nextCheck = Task { [weak self] in
            guard let wait = self.map({ max(0, moment - $0.time) }) else { return }
            guard (try? await Task.sleep(for: .seconds(wait))) != nil, !Task.isCancelled, let self else { return }
            report(watcher.check(at: time, settings: settings.preferences.devices))
        }
    }

    private func lookSoon() {
        looks?.cancel()
        looks = Task { [weak self] in
            var passed = 0.0
            for moment in Self.secondLooks {
                guard (try? await Task.sleep(for: .seconds(moment - passed))) != nil else { return }
                passed = moment
                self?.lookAgain()
            }
        }
    }

    private func lookAgain() {
        guard !watcher.devices.isEmpty else { return }
        input.changed()
        batteries.changed()
    }

    private var time: Double { ProcessInfo.processInfo.systemUptime }

    private func listen(_ name: Notification.Name, _ handle: @escaping @MainActor (DeviceCenter) -> Void) {
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self.map(handle) }
        })
    }
}
