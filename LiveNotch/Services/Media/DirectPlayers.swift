import AppKit
import LiveNotchCore

/// Knows only Music and Spotify, but gets along without the adapter. What they tell everybody is enough for a title,
/// the rest is asked for once the person allows it. Nothing is asked on a schedule, only after something has happened.
@MainActor
final class DirectPlayers: NSObject, MediaSource {
    var changed: (NowPlaying?) -> Void = { _ in }

    private let automation: Automation
    private let scripts = Dictionary(uniqueKeysWithValues: ScriptedPlayer.allCases.map { ($0, PlayerScripting($0)) })
    /// Listens all the time: the message that gives a silent adapter away is also the only one until the next track.
    private var players = ScriptedPlayers()
    private var isOn = false
    private var reading: [ScriptedPlayer: Task<Void, Never>] = [:]
    /// The late look after shuffle and repeat. News that come meanwhile are read at once and do not call it off.
    private var checking: [ScriptedPlayer: Task<Void, Never>] = [:]

    /// A track changes in several steps, and an answer from the middle of them would be of no use.
    private static let calm = 0.15
    /// How long a player needs to do what it was told.
    private static let reaction = 0.3

    init(messages: PlayerMessages, automation: Automation) {
        self.automation = automation
        super.init()
        messages.heard.append { [weak self] news in self?.hear(news) }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(appStarted), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        workspace.addObserver(self, selector: #selector(appEnded), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
    }

    func start() {
        guard !isOn else { return }
        isOn = true
        // Something may have begun before Live Notch started
        for player in ScriptedPlayer.allCases where NSRunningApplication.running(player.rawValue) != nil { read(player) }
        report()
    }

    func stop() {
        isOn = false
        for task in Array(reading.values) + Array(checking.values) { task.cancel() }
        reading = [:]
        checking = [:]
    }

    /// Comes after a click or a swipe, so this is the moment when macOS may ask about the permission.
    func perform(_ order: MediaOrder) {
        guard isOn, let player = players.nowPlaying.flatMap({ ScriptedPlayer(rawValue: $0.app) }), let script = scripts[player] else { return }
        Task {
            let access = await automation.ask(player.rawValue)
            note(access, for: player)
            guard access == .allowed else { return }
            do {
                try await script.perform(order)
                players.took(order, player, at: time)
                report()
            } catch {
                Log.media.notice("\(player.rawValue, privacy: .public) did not take an order: \(String(describing: error), privacy: .public)")
            }
            switch order {
            case .shuffle, .repeats:
                checking[player]?.cancel()
                checking[player] = look(at: player, after: ScriptedPlayers.slowReaction)
            case .command, .seek: read(player, after: Self.reaction)
            }
        }
    }

    /// Spotify says nothing when somebody jumps to another place of the song in its own window.
    func refresh() {
        if let player = players.nowPlaying.flatMap({ ScriptedPlayer(rawValue: $0.app) }) { read(player, after: 0) }
    }

    private func hear(_ news: PlayerNews) {
        players.hear(news, at: time)
        report()
        if news.nowPlaying != nil { read(news.player) }
    }

    private var time: Double { Date.now.timeIntervalSince1970 }

    private func read(_ player: ScriptedPlayer, after delay: Double = calm) {
        reading[player]?.cancel()
        reading[player] = look(at: player, after: delay)
    }

    private func look(at player: ScriptedPlayer, after delay: Double) -> Task<Void, Never>? {
        guard isOn, let script = scripts[player] else { return nil }
        return Task { [weak self, automation] in
            guard (try? await Task.sleep(for: .seconds(delay))) != nil else { return }
            let access = await automation.check(player.rawValue)
            self?.note(access, for: player)
            guard access == .allowed, !Task.isCancelled, let now = try? await script.read(), !Task.isCancelled else { return }
            self?.learn(now, from: player)
            guard self?.needsCover(player) == true, let cover = await Self.cover(from: script), !Task.isCancelled else { return }
            self?.players.learn(cover, of: now.track, from: player)
            self?.report()
        }
    }

    private func learn(_ now: NowPlaying, from player: ScriptedPlayer) {
        players.learn(now, from: player, at: time)
        report()
    }

    private func needsCover(_ player: ScriptedPlayer) -> Bool {
        players.nowPlaying?.app == player.rawValue && players.nowPlaying?.artwork == nil
    }

    private func note(_ access: Automation.Access, for player: ScriptedPlayer) {
        let isRefused = access == .denied
        guard isOn, players.refused.contains(player) != isRefused else { return }
        if isRefused { players.refused.insert(player) } else { players.refused.remove(player) }
        report()
    }

    private func report() { if isOn { changed(players.nowPlaying) } }

    @objc private func appStarted(_ notification: Notification) {
        if let player = Self.player(in: notification) { read(player, after: 1) }
    }

    @objc private func appEnded(_ notification: Notification) {
        guard let player = Self.player(in: notification) else { return }
        reading[player]?.cancel()
        checking[player]?.cancel()
        players.forget(player)
        report()
    }

    private static func player(in notification: Notification) -> ScriptedPlayer? {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        return app?.bundleIdentifier.flatMap(ScriptedPlayer.init)
    }

    private static let coverLimit = 10_000_000
    /// Leaves no cookies and no files behind.
    private static let network = URLSession(configuration: .ephemeral)

    private static func cover(from script: PlayerScripting) async -> NowPlaying.Artwork? {
        switch try? await script.cover() {
        case .data(let data): return NowPlaying.Artwork(data)
        case .address(let address):
            // The only thing here that goes online. The address comes from another app, so it has to be a picture of Spotify
            guard address.scheme == "https", let host = address.host(), ["scdn.co", "spotifycdn.com"].contains(where: { host == $0 || host.hasSuffix("." + $0) }),
                  let (data, response) = try? await network.data(from: address),
                  (response as? HTTPURLResponse)?.statusCode == 200, data.count < coverLimit else { return nil }
            return NowPlaying.Artwork(data)
        case nil: return nil
        }
    }
}
