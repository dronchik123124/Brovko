import Foundation

/// Listens to a helper that tells what is playing, and starts it again when it ends.
public struct MediaStream: Sendable {
    public enum News: Equatable, Sendable {
        case playing(NowPlaying?)
        /// The helper ended too many times in a row. There will be no more news.
        case gaveUp
    }

    private let makeProcess: @Sendable () -> LineProcess
    private let pause: @Sendable (Double) async throws -> Void

    /// - Parameter pause: waits that many seconds. The tests do not want to.
    public init(
        makeProcess: @escaping @Sendable () -> LineProcess,
        pause: @escaping @Sendable (Double) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.makeProcess = makeProcess
        self.pause = pause
    }

    /// Works until it gives up or the task is cancelled, which also ends the helper.
    @concurrent
    public func run(_ report: @Sendable (News) async -> Void) async {
        var policy = RestartPolicy()
        while !Task.isCancelled {
            let start = ContinuousClock.now
            await listen(report)
            guard !Task.isCancelled else { return }
            // Nobody knows what plays until the helper is back
            await report(.playing(nil))
            let life = (ContinuousClock.now - start) / .seconds(1)
            switch policy.ended(after: life) {
            case .restart(let seconds):
                guard (try? await pause(seconds)) != nil else { return }
            case .giveUp:
                return await report(.gaveUp)
            }
        }
    }

    private func listen(_ report: @Sendable (News) async -> Void) async {
        let process = makeProcess()
        process.start()
        defer { process.stop() }
        var reader = MediaStreamReader()
        for await event in process.events {
            switch event {
            case .line(let line):
                let old = reader.nowPlaying
                let isFirst = !reader.hasRead
                guard reader.read(line, at: Date.now.timeIntervalSince1970) else { continue }
                if isFirst || reader.nowPlaying != old { await report(.playing(reader.nowPlaying)) }
            // The next lines only tell what is different from the one that is lost
            case .lineDropped, .ended:
                return
            }
        }
    }
}
