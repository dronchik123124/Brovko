import LiveNotchCore
import Foundation

/// Hears about all players through mediaremote-adapter. macOS tells these things only to its own programs,
/// and perl is one of them, so perl loads the adapter and prints what it learns.
@MainActor
final class MediaAdapter: MediaSource {
    var changed: (NowPlaying?) -> Void = { _ in }
    /// It has ended too many times and will not come back by itself.
    var gaveUp: () -> Void = {}

    private let files = AdapterFiles()
    private var listening: Task<Void, Never>?
    /// News that were on their way when the listening stopped belong to nobody.
    private var round = 0

    /// A command that takes longer than this hangs.
    private static let patience = 5.0
    private static let testPatience = 15.0

    func start() {
        guard listening == nil else { return }
        guard let files else {
            Log.media.error("The media adapter is not in the app")
            return gaveUp()
        }
        round += 1
        let round = round
        // A new track changes several values at once, and the wait turns them into one line
        let stream = MediaStream { files.process(["stream", "--micros", "--debounce=100"]) }
        listening = Task { [weak self] in
            await stream.run { [weak self] news in await self?.hear(news, round: round) }
        }
    }

    /// Ends perl before it returns, so it is safe to call while the app quits.
    func stop() {
        listening?.cancel()
        listening = nil
    }

    func perform(_ order: MediaOrder) {
        guard let process = files?.process(order.arguments) else { return }
        process.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.patience) { process.stop() }
        Task {
            for await event in process.events {
                guard case .ended(let ending) = event, ending != .exited(code: 0) else { continue }
                Log.media.notice("The player did not take \(order.arguments[0], privacy: .public): \(String(describing: ending), privacy: .public)")
            }
        }
    }

    /// Finds out whether macOS still tells perl what plays. When nothing plays, the test makes up a player of its own.
    func works() async -> Bool {
        guard let process = files?.process(["test"]) else { return false }
        process.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.testPatience) { process.stop() }
        for await event in process.events {
            if case .ended(let ending) = event { return ending == .exited(code: 0) }
        }
        return false
    }

    private func hear(_ news: MediaStream.News, round: Int) {
        guard listening != nil, round == self.round else { return }
        switch news {
        case .playing(let now): changed(now)
        case .gaveUp:
            Log.media.error("The media adapter keeps ending")
            stop()
            changed(nil)
            gaveUp()
        }
    }
}

/// Where the parts of the adapter are inside the app.
private struct AdapterFiles: Sendable {
    private static let perl = URL(filePath: "/usr/bin/perl")

    private let script: URL
    private let framework: URL
    private let testClient: URL

    init?(bundle: Bundle = .main) {
        guard
            let script = bundle.url(forResource: "mediaremote-adapter", withExtension: "pl"),
            let framework = bundle.privateFrameworksURL?.appending(path: "MediaRemoteAdapter.framework"),
            let testClient = bundle.url(forAuxiliaryExecutable: "MediaRemoteAdapterTestClient")
        else { return nil }
        self.script = script
        self.framework = framework
        self.testClient = testClient
    }

    func process(_ arguments: [String]) -> LineProcess {
        LineProcess(
            executable: Self.perl,
            arguments: [script.path, framework.path, testClient.path] + arguments,
            // Nothing else is passed on: PERL5LIB or PERL5OPT would change what perl loads
            environment: ["LIVENOTCH_WATCH_PARENT": "1"]
        )
    }
}
