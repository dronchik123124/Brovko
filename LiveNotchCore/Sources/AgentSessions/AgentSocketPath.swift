import Darwin
import Foundation

/// The meeting place of the helper and the app: a socket that only this user can reach.
public struct AgentSocketPath: Equatable, Sendable {
    public let path: String

    /// Nothing if the way to the folder is too long for a socket.
    public init?(folder: URL) {
        path = folder.appending(path: "agent.sock").path(percentEncoded: false)
        guard path.utf8.count < MemoryLayout.size(ofValue: sockaddr_un().sun_path) else { return nil }
    }

    /// Calls `connect` or `bind` with the address.
    public func withAddress<Result>(_ body: (UnsafePointer<sockaddr>, socklen_t) -> Result) -> Result {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        return withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { body($0, size) }
        }
    }

    /// Gives the line to the app if it listens. Otherwise nothing happens, and nobody waits.
    public func send(_ line: Data) {
        guard let socket = Self.makeSocket() else { return }
        defer { close(socket) }
        guard withAddress({ connect(socket, $0, $1) }) == 0 else { return }
        _ = line.withUnsafeBytes { write(socket, $0.baseAddress, $0.count) }
    }

    /// Whether another copy of the app listens there already.
    public var isAnswered: Bool {
        guard let socket = Self.makeSocket() else { return false }
        defer { close(socket) }
        return withAddress { connect(socket, $0, $1) } == 0
    }

    public static func makeSocket() -> Int32? {
        let socket = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard socket >= 0 else { return nil }
        var yes: Int32 = 1
        setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        _ = fcntl(socket, F_SETFL, O_NONBLOCK)
        _ = fcntl(socket, F_SETFD, FD_CLOEXEC)
        return socket
    }
}
