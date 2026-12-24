import Foundation
import os

/// Runs a command and hands over what it prints, line by line.
///
/// Starting, reading and waiting happen on a thread of its own, which sleeps in `read` most of the
/// time. The caller only sees `events`, so nothing here can hold up the main actor.
public final class LineProcess: Sendable {
    public enum Event: Equatable, Sendable {
        case line(Data)
        /// A line was too long to keep. Differences that come after it no longer add up.
        case lineDropped
        /// Always the last event
        case ended(Ending)
    }

    public enum Ending: Equatable, Sendable {
        case exited(code: Int32)
        case killed(signal: Int32)
        case couldNotStart
    }

    private enum Phase {
        case waiting, running, stopped
    }

    /// Meant for one reader. When the task that reads it is cancelled, the process is stopped.
    public let events: AsyncStream<Event>

    private let continuation: AsyncStream<Event>.Continuation
    private let process = Process()
    private let output = Pipe()
    private let phase = OSAllocatedUnfairLock(initialState: Phase.waiting)
    private let lineLimit: Int

    public init(
        executable: URL,
        arguments: [String],
        environment: [String: String] = [:],
        lineLimit: Int = 32 * 1024 * 1024
    ) {
        (events, continuation) = AsyncStream.makeStream(of: Event.self)
        self.lineLimit = lineLimit
        process.executableURL = executable
        process.arguments = arguments
        process.environment = environment
        process.standardInput = FileHandle.nullDevice
        // The adapter quotes media metadata in its messages, so they must not end up in a log
        process.standardError = FileHandle.nullDevice
        process.standardOutput = output
    }

    /// Call it once.
    public func start() {
        continuation.onTermination = { [weak self] _ in self?.stop() }
        let thread = Thread { [self] in run() }
        thread.name = "LineProcess"
        thread.qualityOfService = .utility
        thread.start()
    }

    /// Returns at once. The end is reported through `events`.
    public func stop() {
        let wasRunning = phase.withLock { phase in
            defer { phase = .stopped }
            return phase == .running
        }
        guard wasRunning else { return }
        process.terminate()
        // The adapter loses a SIGTERM that arrives before its run loop has started
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1) { [process] in
            if process.isRunning {
                kill(process.processIdentifier, SIGKILL)
            }
        }
    }

    private func run() {
        let ending = launch() ? readToEnd() : .couldNotStart
        phase.withLock { $0 = .stopped }
        continuation.yield(.ended(ending))
        continuation.finish()
    }

    private func launch() -> Bool {
        // Held through the launch, so that stop() finds either nothing to stop or a real process
        phase.withLock { phase in
            guard phase == .waiting, (try? process.run()) != nil else { return false }
            phase = .running
            return true
        }
    }

    private func readToEnd() -> Ending {
        let descriptor = output.fileHandleForReading.fileDescriptor
        let chunk = UnsafeMutableRawBufferPointer.allocate(byteCount: 64 * 1024, alignment: 1)
        defer { chunk.deallocate() }
        var buffer = LineBuffer(limit: lineLimit)
        while true {
            let count = read(descriptor, chunk.baseAddress, chunk.count)
            if count < 0, errno == EINTR { continue }
            // What is left without a newline was cut off by the end of the process
            guard count > 0 else { break }
            for piece in buffer.append(UnsafeRawBufferPointer(rebasing: chunk[..<count])) {
                switch piece {
                case .line(let line): continuation.yield(.line(line))
                case .dropped: continuation.yield(.lineDropped)
                }
            }
        }
        process.waitUntilExit()
        return process.terminationReason == .uncaughtSignal
            ? .killed(signal: process.terminationStatus)
            : .exited(code: process.terminationStatus)
    }
}
