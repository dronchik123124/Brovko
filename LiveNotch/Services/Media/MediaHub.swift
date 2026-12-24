import LiveNotchCore
import Foundation
import Observation

/// Chooses who tells about the music: the adapter, which hears every app, or Music and Spotify themselves.
@MainActor
@Observable
final class MediaHub: MediaSource {
    /// The adapter does not work on this Mac, so only Music and Spotify are left.
    private(set) var isAdapterBroken = false

    @ObservationIgnored var changed: (NowPlaying?) -> Void = { _ in }

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let adapter = MediaAdapter()
    @ObservationIgnored private let direct: DirectPlayers
    @ObservationIgnored private var active: (any MediaSource)?
    @ObservationIgnored private var isOn = false
    @ObservationIgnored private var update: ObservedUpdate<Bool>?

    @ObservationIgnored private var doubt = AdapterDoubt()
    @ObservationIgnored private var nextDoubt: Task<Void, Never>?
    /// The test makes up a player that everybody on this Mac can see, so one time has to be enough.
    @ObservationIgnored private var isTested = false

    /// The name of the track the test makes up.
    private static let testTitle = "Is It Broken Yet?"

    init(settings: AppSettings, messages: PlayerMessages, automation: Automation) {
        self.settings = settings
        direct = DirectPlayers(messages: messages, automation: automation)
        messages.heard.append { [weak self] news in self?.compare(news) }
        for source in [adapter, direct] as [any MediaSource] {
            source.changed = { [weak self, unowned source] now in self?.hear(now, from: source) }
        }
        adapter.gaveUp = { [weak self] in
            self?.leaveAdapter()
            self?.testAdapter()
        }
    }

    func start() {
        guard !isOn else { return }
        isOn = true
        update = ObservedUpdate { [settings] in settings.preferences.music.asksPlayersDirectly } apply: { [unowned self] _ in choose() }
    }

    func stop() {
        isOn = false
        update = nil
        nextDoubt?.cancel()
        active?.stop()
        active = nil
    }

    func perform(_ order: MediaOrder) { active?.perform(order) }
    func refresh() { active?.refresh() }

    /// For the button in the settings.
    func tryAdapterAgain() {
        isTested = false
        isAdapterBroken = false
        choose()
    }

    private func choose() {
        guard isOn else { return }
        let next: any MediaSource = isAdapterBroken || settings.preferences.music.asksPlayersDirectly ? direct : adapter
        guard next !== active else { return }
        if let active {
            active.stop()
            changed(nil)
        }
        active = next
        doubt = AdapterDoubt()
        next.start()
    }

    private func hear(_ now: NowPlaying?, from source: any MediaSource) {
        guard source === active else { return }
        let now = now?.title == Self.testTitle ? nil : now
        if source === adapter { doubt.adapterSaid(now) }
        changed(now)
    }

    private func compare(_ news: PlayerNews) {
        guard active === adapter, !isTested else { return }
        doubt.playerSaid(isPlaying: news.isPlaying, at: Self.time)
        nextDoubt?.cancel()
        guard let moment = doubt.nextCheck else { return }
        nextDoubt = Task { [weak self] in
            guard (try? await Task.sleep(for: .seconds(max(0, moment - Self.time)))) != nil, let self else { return }
            if active === adapter, doubt.isDeaf(at: Self.time) { testAdapter() }
        }
    }

    private func leaveAdapter() {
        isAdapterBroken = true
        choose()
    }

    private func testAdapter() {
        guard !isTested else { return }
        isTested = true
        Task {
            let works = await adapter.works()
            Log.media.notice("The media adapter \(works ? "works" : "does not work", privacy: .public)")
            if works, isAdapterBroken {
                isAdapterBroken = false
                choose()
            } else if !works {
                leaveAdapter()
            }
        }
    }

    private static var time: Double { ProcessInfo.processInfo.systemUptime }
}
