import AppKit
import LiveNotchCore

/// Connects the Focus and the island.
@MainActor
final class FocusCenter {
    private static let sleepSound = NSSound(named: "Purr")

    private let settings: AppSettings
    private let model: NoticeModel
    private let send: (IslandEvent) -> Void
    private var watcher = FocusWatcher()
    private var nextCheck: Task<Void, Never>?

    init(settings: AppSettings, model: NoticeModel, send: @escaping (IslandEvent) -> Void) {
        self.settings = settings
        self.model = model
        self.send = send
    }

    func start() {
        FocusReports.shared.received = { [unowned self] in receive($0) }
        Task {
            do {
                watcher.begin(with: try await FocusFilter.current.mode)
            } catch {
                Log.notices.error("cannot read the Focus filter: \(error.localizedDescription, privacy: .public)")
                watcher.begin(with: nil)
            }
            model.focus = watcher.mode
        }
    }

    func stop() {
        nextCheck?.cancel()
        FocusReports.shared.received = nil
    }

    func receive(_ mode: FocusMode?) {
        report(watcher.receive(mode, at: time))
        nextCheck?.cancel()
        guard let moment = watcher.nextCheck else { return }
        nextCheck = Task { [weak self] in
            guard let wait = self.map({ max(0, moment - $0.time) }) else { return }
            guard (try? await Task.sleep(for: .seconds(wait))) != nil, !Task.isCancelled, let self else { return }
            report(watcher.check(at: time))
        }
    }

    func demonstrate() { show(FocusNews(mode: model.focus ?? FocusMode(kind: .work), isOn: true)) }

    static func playSleep() {
        sleepSound?.stop()
        sleepSound?.play()
    }

    private func report(_ news: FocusNews?) {
        model.focus = watcher.mode
        guard let news else { return }
        let wanted = settings.preferences.focus
        if wanted.tells(news) { show(news) }
        if wanted.sounds(news), !settings.isPaused { Self.playSleep() }
    }

    private func show(_ news: FocusNews) {
        model.focusNews = news
        send(.overlay(.alert(.focus), seconds: settings.preferences.focus.duration))
    }

    private var time: Double { ProcessInfo.processInfo.systemUptime }
}
