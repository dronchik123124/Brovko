import Foundation

/// Cuts a stream of bytes into lines.
///
/// Only the newline byte ends a line. `AsyncLineSequence` also splits at U+2028, U+2029 and U+0085,
/// which are allowed inside a JSON string and do turn up in titles.
public struct LineBuffer: Sendable {
    public enum Piece: Equatable, Sendable {
        case line(Data)
        /// The line was longer than the limit and is lost.
        case dropped
    }

    private let limit: Int
    private var pending = Data()
    private var isDropping = false

    public init(limit: Int) { self.limit = limit }

    public mutating func append(_ chunk: UnsafeRawBufferPointer) -> [Piece] {
        var pieces: [Piece] = []
        var rest = chunk
        // Only the new bytes are searched, so a line of several megabytes costs no more than its size
        while let start = rest.baseAddress, let newline = memchr(start, 0x0A, rest.count) {
            let length = start.distance(to: UnsafeRawPointer(newline))
            add(UnsafeRawBufferPointer(rebasing: rest[..<length]))
            pieces.append(isDropping ? .dropped : .line(pending))
            pending = Data()
            isDropping = false
            rest = UnsafeRawBufferPointer(rebasing: rest[(length + 1)...])
        }
        add(rest)
        return pieces
    }

    private mutating func add(_ bytes: UnsafeRawBufferPointer) {
        guard !isDropping else { return }
        if pending.count + bytes.count > limit {
            isDropping = true
            pending = Data()
        } else {
            pending.append(contentsOf: bytes)
        }
    }
}
