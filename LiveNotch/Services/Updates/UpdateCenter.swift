import Foundation
import LiveNotchCore
import Observation

/// Asks GitHub whether there is a newer version and says so. It downloads and installs nothing by itself.
@MainActor
@Observable
final class UpdateCenter {
    private(set) var memory: UpdateMemory
    private(set) var isAsking = false
    private(set) var hasFailed = false

    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var current = AppVersion(AppInfo.version)
    @ObservationIgnored private var schedule: Task<Void, Never>?
    @ObservationIgnored private var update: ObservedUpdate<Bool>?

    private static let key = "updates"

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        // By default these would name the version of macOS and the languages of the person
        configuration.httpAdditionalHeaders = [
            "User-Agent": "LiveNotch", "Accept-Language": "en", "Accept": "application/vnd.github+json",
        ]
        return URLSession(configuration: configuration)
    }()

    init(settings: AppSettings, defaults: UserDefaults = .standard) {
        self.settings = settings
        self.defaults = defaults
        memory = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(UpdateMemory.self, from: $0) } ?? UpdateMemory()
    }

    /// The version worth telling about.
    var newer: Release? { current.flatMap(memory.update) }

    func start() {
        update = ObservedUpdate { [settings] in settings.preferences.updates.isAutomatic } apply: { [weak self] isAutomatic in
            self?.run(isAutomatic)
        }
    }

    func stop() { schedule?.cancel() }

    func check() async {
        guard !isAsking else { return }
        isAsking = true
        hasFailed = false
        let answer = await Self.ask()
        hasFailed = !memory.receive(answer, at: Date.now.timeIntervalSince1970)
        isAsking = false
        defaults.set(try? JSONEncoder().encode(memory), forKey: Self.key)
    }

    #if DEBUG
    /// Behaves as an older version, so that the news can be seen before there is any. Without a version there is no answer.
    func pretend(newest version: AppVersion?) {
        guard let version else { return hasFailed = true }
        current = AppVersion("0.0.1")
        memory.receive(.newest(Release(version: version, page: Repository.releases)), at: Date.now.timeIntervalSince1970)
    }
    #endif

    private func run(_ isAutomatic: Bool) {
        schedule?.cancel()
        guard isAutomatic else { return }
        schedule = Task { [weak self] in
            while let wait = self?.memory.wait(at: Date.now.timeIntervalSince1970) {
                // Nobody needs the answer to the minute, and macOS can wake up for it together with something else
                guard (try? await Task.sleep(for: .seconds(wait), tolerance: .seconds(wait / 10))) != nil else { return }
                await self?.check()
            }
        }
    }

    private static func ask() async -> ReleaseAnswer {
        do {
            let (data, response) = try await session.data(from: Repository.latestRelease)
            return ReleaseAnswer(status: (response as? HTTPURLResponse)?.statusCode ?? 0, data: data)
        } catch {
            Log.app.notice("No answer about new versions: \(error.localizedDescription, privacy: .public)")
            return .unclear
        }
    }
}
