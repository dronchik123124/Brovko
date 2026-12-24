import LiveNotchCore
import Foundation

/// Hears what the helper says about Claude Code sessions.
///
/// Any program of the same user can write here, so a message is only something to show. Nothing is ever done because of it.
@MainActor
final class AgentSocket {
    var received: (AgentMessage) -> Void = { _ in }

    private let folder: URL
    private let queue = DispatchQueue(label: "LiveNotch.agentSessions", qos: .utility)
    private var listener: (any DispatchSourceRead)?

    init(folder: URL) { self.folder = folder }

    func start() {
        guard listener == nil else { return }
        guard let path = AgentSocketPath(folder: folder), let socket = AgentSocketPath.makeSocket() else {
            return Log.agents.error("No place for the socket")
        }
        guard !path.isAnswered else {
            close(socket)
            return Log.agents.error("Another copy of Live Notch listens to the sessions already")
        }
        // Left by a copy that did not end well
        unlink(path.path)
        // The folder keeps other users out during the moment before the socket gets its own mode
        guard path.withAddress({ bind(socket, $0, $1) }) == 0, chmod(path.path, 0o600) == 0, listen(socket, 64) == 0 else {
            close(socket)
            return Log.agents.error("The socket cannot be opened: \(errno)")
        }
        let source = DispatchSource.makeReadSource(fileDescriptor: socket, queue: queue)
        source.setEventHandler(handler: Self.answer(on: socket) { [weak self] message in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.received(message) }
            }
        })
        // Runs on the queue of the socket. Without @Sendable it would belong to the main actor and stop the app there.
        source.setCancelHandler { @Sendable in close(socket) }
        source.resume()
        listener = source
    }

    func stop() {
        guard let listener else { return }
        listener.cancel()
        self.listener = nil
        if let path = AgentSocketPath(folder: folder) { unlink(path.path) }
    }

    private nonisolated static func answer(on socket: Int32, _ receive: @escaping @Sendable (AgentMessage) -> Void) -> @Sendable () -> Void {
        {
            while case let connection = accept(socket, nil, nil), connection >= 0 {
                defer { close(connection) }
                guard isOwn(connection), let line = read(from: connection) else { continue }
                if let message = try? JSONDecoder().decode(AgentMessage.self, from: line) { receive(message) }
            }
        }
    }

    private nonisolated static func isOwn(_ connection: Int32) -> Bool {
        var user = uid_t.max
        var group = gid_t.max
        return getpeereid(connection, &user, &group) == 0 && user == getuid()
    }

    /// The helper writes one short line and leaves at once. Whoever is slower or says more is not the helper.
    private nonisolated static func read(from connection: Int32) -> Data? {
        // A connection takes over the mode of the listening socket, which never waits
        _ = fcntl(connection, F_SETFL, 0)
        var patience = timeval(tv_sec: 0, tv_usec: 100_000)
        setsockopt(connection, SOL_SOCKET, SO_RCVTIMEO, &patience, socklen_t(MemoryLayout<timeval>.size))
        var line = Data()
        var piece = [UInt8](repeating: 0, count: AgentMessage.sizeLimit)
        while true {
            let count = Darwin.read(connection, &piece, piece.count)
            guard count >= 0 else { return nil }
            if count == 0 { return line }
            line.append(contentsOf: piece[..<count])
            guard line.count < AgentMessage.sizeLimit else { return nil }
        }
    }
}
