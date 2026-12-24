import AppKit
import LiveNotchCore
import Observation

/// Connects the players and the island: hears what plays, decides what is worth showing and passes the buttons on.
@MainActor
final class MusicCenter: NSObject {
    let model = MusicModel()

    private let settings: AppSettings
    private let source: any MediaSource
    private let extras: TrackExtras
    private let covers = CoverReader()
    private let send: (IslandEvent) -> Void
    private let isWatched: () -> Bool
    private let skipsChanged: (Set<IslandEffect.Skip>) -> Void

    private var session = MediaSession()
    private var update: ObservedUpdate<Wanted>?
    private var isOn = false
    private var hasTrack = false
    private var nextCheck: Task<Void, Never>?
    private var reading: Task<Void, Never>?
    private var readArtwork: Int?
    /// What the session counted when the cover was last given to the model.
    private var seenTurns = 0
    private var asking: Task<Void, Never>?

    private struct Wanted: Equatable {
        var isOn: Bool
        var music: MusicSettings
    }

    /// - Parameter isWatched: whether an open card shows the music right now.
    init(
        settings: AppSettings, source: any MediaSource, extras: TrackExtras, send: @escaping (IslandEvent) -> Void, isWatched: @escaping () -> Bool,
        skipsChanged: @escaping (Set<IslandEffect.Skip>) -> Void
    ) {
        self.settings = settings
        self.source = source
        self.extras = extras
        self.send = send
        self.isWatched = isWatched
        self.skipsChanged = skipsChanged
        super.init()
        model.perform = { [source] order in source.perform(order) }
        model.openPlayer = { [unowned self] in openPlayer() }
        model.setFavorite = { [unowned self] in setFavorite($0) }
        model.copyLink = { [unowned self] in copyLink() }
        model.refresh = { [unowned self] in
            source.refresh()
            askFavorite()
        }
        if #available(macOS 14.4, *) {
            let wave = LiveWave()
            wave.deafnessChanged = { [model] in model.isWaveDeaf = $0 }
            model.wave = wave
            model.hearAgain = { [weak wave] in wave?.tryAgain() }
        }
        source.changed = { [unowned self] now in show(session.receive(now, at: time)) }
    }

    func start() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(frontAppChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        update = ObservedUpdate { [settings] in
            Wanted(isOn: !settings.isPaused && settings.preferences.music.isOn, music: settings.preferences.music)
        } apply: { [unowned self] in follow($0) }
    }

    func stop() { source.stop() }

    private func follow(_ wanted: Wanted) {
        if model.settings != wanted.music { model.settings = wanted.music }
        session.idleDuration = wanted.music.idleDuration
        coverIfPlayerIsInFront()
        followSound()
        askFavorite()
        guard wanted.isOn != isOn else { return }
        isOn = wanted.isOn
        if isOn { return source.start() }
        source.stop()
        // Nobody knows what will play when it goes on
        show(session.receive(nil, at: time))
    }

    @objc private func frontAppChanged() { coverIfPlayerIsInFront() }

    private func coverIfPlayerIsInFront(after events: [MediaSession.Event] = []) {
        let isInFront = session.shown.map { $0.app == NSWorkspace.shared.frontmostApplication?.bundleIdentifier } ?? false
        let more = session.cover(model.settings.hidesBehindPlayer && isInFront)
        // What has begun in front of the person should not even flash in the island
        report(events.contains(.started) && more.contains(.ended) ? [] : events + more)
    }

    private var time: Double { ProcessInfo.processInfo.systemUptime }

    /// The content comes first, so the island never opens around the previous track.
    private func show(_ events: [MediaSession.Event]) {
        let track = model.now?.track
        // After the end the last track stays in the model, or it would go blank while the island still closes
        if session.shown != nil {
            model.follow(session.shown)
            showCover()
        }
        skipsChanged(session.shown?.skips ?? [])
        if hasTrack != (session.shown != nil) {
            hasTrack.toggle()
            send(.contentChanged(.nowPlaying, isThere: hasTrack))
        }
        if model.now?.track != track {
            model.isFavorite = nil
            askFavorite()
            model.hearAgain()
        }
        followSound()
        // The next track may belong to another player
        coverIfPlayerIsInFront(after: events)
        planCheck()
    }

    private func report(_ events: [MediaSession.Event]) {
        for event in events {
            switch event {
            case .started: send(.activityStarted(.nowPlaying))
            case .newTrack:
                send(.activityChanged(.nowPlaying))
                if model.settings.peeks { send(.overlay(.peek(.nowPlaying), seconds: model.settings.peekDuration)) }
            case .ended: send(.activityEnded(.nowPlaying))
            }
        }
    }

    private func followSound() {
        guard #available(macOS 14.4, *), let wave = model.wave as? LiveWave else { return }
        wave.source = session.shown.map { now in
            let copies = NSRunningApplication.runningApplications(withBundleIdentifier: now.app)
            return SoundSource(bundleID: now.app, pid: now.process, appPIDs: Set(copies.map(\.processIdentifier)))
        }
        wave.conditions.isPlaying = session.shown?.isPlaying == true
        wave.conditions.isEnabled = settings.preferences.music.hearsSound
    }

    /// Only when the star can be seen, and never more often than the track changes or the card opens.
    private func askFavorite() {
        guard let now = session.shown, now.extraButton(settings.preferences.music.extraButton) == .favorite else { return }
        asking?.cancel()
        asking = Task { [weak self, extras] in
            let isFavorite = await extras.isFavorite(now)
            if !Task.isCancelled, let self, model.now?.track == now.track { model.isFavorite = isFavorite }
        }
    }

    private func setFavorite(_ isFavorite: Bool) {
        guard let now = session.shown else { return }
        asking?.cancel()
        Task {
            let answer = await extras.setFavorite(now, isFavorite)
            if model.now?.track == now.track { model.isFavorite = answer }
        }
    }

    private func copyLink() {
        guard let now = session.shown else { return }
        Task {
            guard let link = await extras.link(to: now) else { return model.answer(.failed) }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(link.absoluteString, forType: .string)
            model.answer(.done)
        }
    }

    private func planCheck() {
        nextCheck?.cancel()
        guard let moment = session.nextCheck else { return }
        nextCheck = Task { [weak self] in
            guard let wait = self.map({ max(0, moment - $0.time) }) else { return }
            guard (try? await Task.sleep(for: .seconds(wait))) != nil, !Task.isCancelled, let self else { return }
            show(session.check(at: time, isWatched: isWatched()))
        }
    }

    /// The old cover stays until the new one is decoded.
    private func showCover() {
        let artwork = session.shown?.artwork
        guard artwork?.id != readArtwork else {
            // The next song of an album has the same picture, and it turns over all the same
            if reading == nil { model.face.turns = nextTurns() }
            return
        }
        readArtwork = artwork?.id
        reading?.cancel()
        reading = nil
        guard let artwork else {
            model.face = MusicModel.Face(turns: nextTurns())
            return
        }
        reading = Task { [weak self, covers] in
            let cover = await covers.cover(of: artwork)
            guard let self, !Task.isCancelled else { return }
            reading = nil
            model.face = MusicModel.Face(cover: cover, turns: nextTurns())
        }
    }

    /// Without the turn the next cover only fades in over the old one.
    private func nextTurns() -> Int {
        guard seenTurns != session.coverTurns else { return model.face.turns }
        seenTurns = session.coverTurns
        return model.face.turns + (model.settings.turnsCover ? 1 : 0)
    }

    private func openPlayer() {
        guard let app = model.now?.app, let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else { return }
        NSWorkspace.shared.openApplication(at: place, configuration: NSWorkspace.OpenConfiguration())
    }
}
