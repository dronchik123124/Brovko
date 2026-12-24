import Foundation

/// A JSON text and the places of its parts, so that one part can change while every other byte stays.
/// Reading and writing the whole file through a dictionary would lose the order of the keys and the look of the file.
struct JSONText {
    struct Trouble: Error {}

    struct Member {
        var key: String
        var start: Int
        var value: Value
    }

    struct Value {
        enum Kind {
            case object([Member])
            case array([Value])
            case scalar
        }

        var kind: Kind
        var range: Range<Int>

        var members: [Member]? { if case .object(let members) = kind { members } else { nil } }
        var items: [Value]? { if case .array(let items) = kind { items } else { nil } }

        subscript(key: String) -> Value? { members?.last { $0.key == key }?.value }
    }

    private(set) var bytes: [UInt8]
    private(set) var root: Value

    init(_ data: Data) throws {
        // The scanner below looks only at the structure, this one checks every number and word
        guard (try? JSONSerialization.jsonObject(with: data)) != nil else { throw Trouble() }
        bytes = [UInt8](data)
        root = try Self.scan(bytes)
    }

    var data: Data { Data(bytes) }

    func content(of value: Value) -> Any? {
        try? JSONSerialization.jsonObject(with: Data(bytes[value.range]), options: .fragmentsAllowed)
    }

    /// What one more level adds to the start of a line.
    var indent: String {
        guard let first = root.members?.first else { return "  " }
        let before = bytes[..<first.start].reversed().prefix { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") }
        let isOwnLine = bytes[..<(first.start - before.count)].last == UInt8(ascii: "\n")
        return isOwnLine && !before.isEmpty ? String(decoding: before.reversed(), as: UTF8.self) : "  "
    }

    /// Puts one more member or item at the end of an object or an array.
    /// - Parameter depth: how many levels down the new part is.
    mutating func append(_ part: String, to container: Value, depth: Int) throws {
        let margin = String(repeating: indent, count: depth)
        let text = "\n" + part.split(separator: "\n", omittingEmptySubsequences: false).map { margin + $0 }.joined(separator: "\n")
        let last = container.members?.last?.value ?? container.items?.last
        if let last {
            // Whatever stood between the last part and the bracket stays there
            let end = bytes[last.range.upperBound..<container.range.upperBound - 1].contains(UInt8(ascii: "\n")) ? "" : closing(depth)
            bytes.insert(contentsOf: Array(("," + text + end).utf8), at: last.range.upperBound)
        } else {
            bytes.replaceSubrange(container.range.lowerBound + 1..<container.range.upperBound - 1, with: Array((text + closing(depth)).utf8))
        }
        root = try Self.scan(bytes)
    }

    private func closing(_ depth: Int) -> String { "\n" + String(repeating: indent, count: depth - 1) }

    /// Takes out one member or item together with its comma.
    mutating func remove(_ index: Int, from container: Value) throws {
        let parts = container.members?.map { $0.start..<$0.value.range.upperBound } ?? container.items?.map(\.range) ?? []
        let range = if index > 0 {
            parts[index - 1].upperBound..<parts[index].upperBound
        } else if parts.count > 1 {
            parts[0].lowerBound..<parts[1].lowerBound
        } else {
            container.range.lowerBound + 1..<container.range.upperBound - 1
        }
        bytes.removeSubrange(range)
        root = try Self.scan(bytes)
    }

    private static func scan(_ bytes: [UInt8]) throws -> Value {
        var scanner = Scanner(bytes: bytes)
        // Some editors put a mark in front of the text
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { scanner.place = 3 }
        let value = try scanner.value(depth: 0)
        scanner.skipSpace()
        guard scanner.place == bytes.count else { throw Trouble() }
        return value
    }

    private struct Scanner {
        let bytes: [UInt8]
        var place = 0

        mutating func value(depth: Int) throws -> Value {
            guard depth < 100 else { throw Trouble() }
            skipSpace()
            let start = place
            switch try peek() {
            case UInt8(ascii: "{"):
                let members = try list(until: UInt8(ascii: "}")) { scanner in
                    scanner.skipSpace()
                    let start = scanner.place
                    let key = try scanner.string()
                    scanner.skipSpace()
                    try scanner.expect(UInt8(ascii: ":"))
                    return Member(key: key, start: start, value: try scanner.value(depth: depth + 1))
                }
                return Value(kind: .object(members), range: start..<place)
            case UInt8(ascii: "["):
                let items = try list(until: UInt8(ascii: "]")) { try $0.value(depth: depth + 1) }
                return Value(kind: .array(items), range: start..<place)
            case UInt8(ascii: "\""):
                _ = try string()
                return Value(kind: .scalar, range: start..<place)
            default:
                let ends = Set(",]} \t\r\n".utf8)
                while place < bytes.count, !ends.contains(bytes[place]) { place += 1 }
                guard place > start else { throw Trouble() }
                return Value(kind: .scalar, range: start..<place)
            }
        }

        private mutating func list<Part>(until end: UInt8, _ part: (inout Scanner) throws -> Part) throws -> [Part] {
            place += 1
            skipSpace()
            var parts: [Part] = []
            if try peek() == end {
                place += 1
                return parts
            }
            while true {
                parts.append(try part(&self))
                skipSpace()
                let next = try peek()
                place += 1
                if next == end { return parts }
                guard next == UInt8(ascii: ",") else { throw Trouble() }
            }
        }

        private mutating func string() throws -> String {
            let start = place
            try expect(UInt8(ascii: "\""))
            while try peek() != UInt8(ascii: "\"") { place += bytes[place] == UInt8(ascii: "\\") ? 2 : 1 }
            place += 1
            let text = try? JSONSerialization.jsonObject(with: Data(bytes[start..<place]), options: .fragmentsAllowed)
            guard let text = text as? String else { throw Trouble() }
            return text
        }

        private mutating func expect(_ byte: UInt8) throws {
            guard try peek() == byte else { throw Trouble() }
            place += 1
        }

        private func peek() throws -> UInt8 {
            guard place < bytes.count else { throw Trouble() }
            return bytes[place]
        }

        mutating func skipSpace() {
            while place < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[place]) { place += 1 }
        }
    }
}
