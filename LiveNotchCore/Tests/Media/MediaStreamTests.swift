import Foundation
import os
import Testing
@testable import LiveNotchCore

@Suite(.timeLimit(.minutes(1)))
struct MediaStreamTests {
    private final class Diary: Sendable {
        private let entries = OSAllocatedUnfairLock(initialState: (news: [MediaStream.News](), pauses: [Double](), starts: 0))
        var news: [MediaStream.News] { entries.withLock { $0.news } }
        var pauses: [Double] { entries.withLock { $0.pauses } }
        var starts: Int { entries.withLock { $0.starts } }
        func add(_ item: MediaStream.News) { entries.withLock { $0.news.append(item) } }
        func add(pause: Double) { entries.withLock { $0.pauses.append(pause) } }
        func addStart() -> Int { entries.withLock { $0.starts += 1; return $0.starts } }
    }

    private let diary = Diary()

    private func stream(lineLimit: Int = 4096, _ script: @escaping @Sendable (Int) -> String) -> MediaStream {
        MediaStream { [diary] in
            LineProcess(executable: URL(filePath: "/bin/sh"), arguments: ["-c", script(diary.addStart())], lineLimit: lineLimit)
        } pause: { [diary] in diary.add(pause: $0) }
    }

    private static func line(_ title: String, diff: Bool = false) -> String {
        #"echo '{"type":"data","diff":\#(diff),"payload":{"title":"\#(title)","playing":true}}'"#
    }

    private var titles: [String?] {
        diary.news.compactMap { if case .playing(let now) = $0 { .some(now?.title) } else { nil } }
    }

    @Test func aHelperThatKeepsEndingIsStartedAgainWithLongerPausesAndThenLeft() async {
        await stream { _ in "exit 1" }.run { [diary] in diary.add($0) }
        #expect(diary.pauses == [1, 2, 4, 8, 16])
        #expect(diary.starts == 6)
        #expect(diary.news.last == .gaveUp)
    }

    @Test func onlyRealChangesAreNewsAndTheFirstLineAlwaysIs() async {
        let one = Self.line("one")
        let script = #"echo '{"type":"data","diff":false,"payload":{}}'; \#(one); \#(one); echo nonsense; \#(Self.line("two", diff: true))"#
        await stream { $0 == 1 ? script : "exit 1" }.run { [diary] in diary.add($0) }
        #expect(titles.prefix(4) == [nil, "one", "two", nil])
    }

    @Test func aLostLineStartsTheHelperAnew() async {
        let long = Self.line(String(repeating: "x", count: 500))
        let scripts = ["\(Self.line("one")); \(long); \(Self.line("wrong", diff: true)); exec sleep 30", Self.line("right")]
        await stream(lineLimit: 300) { $0 <= 2 ? scripts[$0 - 1] : "exit 1" }.run { [diary] in diary.add($0) }
        #expect(titles.prefix(4) == ["one", nil, "right", nil])
    }

    @Test func cancellingEndsTheHelperAndIsNotAFailure() async throws {
        let note = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: note) }
        let stream = stream { _ in "echo $$ > '\(note.path)'; \(Self.line("one")); exec sleep 30" }
        let task = Task { [diary] in await stream.run { diary.add($0) } }
        while diary.news.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
        task.cancel()
        await task.value
        #expect(titles == ["one"])
        #expect(diary.starts == 1)
        let pid = try #require(pid_t(String(contentsOf: note, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)))
        for _ in 0..<100 where kill(pid, 0) == 0 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(kill(pid, 0) == -1)
    }
}
