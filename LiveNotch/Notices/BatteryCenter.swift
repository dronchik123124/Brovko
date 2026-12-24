import AppKit
import LiveNotchCore

/// Connects the battery of this Mac and the island.
@MainActor
final class BatteryCenter {
    private let settings: AppSettings
    private let model: NoticeModel
    private let send: (IslandEvent) -> Void
    private let monitor = BatteryMonitor()
    private var watcher = BatteryWatcher()

    init(settings: AppSettings, model: NoticeModel, send: @escaping (IslandEvent) -> Void) {
        self.settings = settings
        self.model = model
        self.send = send
    }

    func start() {
        monitor.changed = { [unowned self] in receive($0) }
        monitor.start()
    }

    func stop() { monitor.stop() }

    func receive(_ reading: BatteryReading) {
        let wanted = settings.preferences.battery
        if let news = watcher.receive(reading, at: ProcessInfo.processInfo.systemUptime, settings: wanted) {
            guard settings.preferences.focus.allows(\.allowsBattery, during: model.focus) else { return }
            show(news, reading)
            if news == .low, wanted.soundsLow, !settings.isPaused { NoticeSound.play() }
        } else {
            model.battery?.reading = reading
        }
    }

    /// Lets the person see a notice without looking for a cable.
    func demonstrate() {
        guard let reading = PowerSources.battery else { return }
        show(reading.isPluggedIn ? .pluggedIn : .unplugged, reading)
    }

    private func show(_ news: BatteryNews, _ reading: BatteryReading) {
        let wanted = settings.preferences.battery
        model.lowBattery = wanted.lowLevel
        model.battery = NoticeModel.Battery(news: news, reading: reading)
        send(.overlay(.alert(.battery), seconds: wanted.duration))
    }
}

@MainActor
enum NoticeSound {
    private static let sound = NSSound(named: "Funk")

    static func play() {
        sound?.stop()
        sound?.play()
    }
}
