import Darwin
import Foundation
import Testing
@testable import LiveNotchCore

@Suite(.timeLimit(.minutes(1)))
struct LineProcessTests {
    private func shell(_ script: String, lineLimit: Int = 1024) -> LineProcess {
        LineProcess(executable: URL(filePath: "/bin/sh"), arguments: ["-c", script], lineLimit: lineLimit)
    }

    private func run(_ process: LineProcess) async -> [LineProcess.Event] {
        process.start()
        return await process.events.reduce(into: []) { $0.append($1) }
    }

    @Test func linesComeInOrderAndTheEndIsLast() async {
        let events = await run(shell("printf 'one\\ntwo\\n'; printf 'cut off'; exit 3"))
        #expect(events == [.line(Data("one".utf8)), .line(Data("two".utf8)), .ended(.exited(code: 3))])
    }

    @Test func aLineThatIsTooLongIsReportedAndNotKept() async {
        let events = await run(shell("printf '%0200d\\nshort\\n' 0", lineLimit: 100))
        #expect(events == [.lineDropped, .line(Data("short".utf8)), .ended(.exited(code: 0))])
    }

    @Test func aMissingProgramIsNotACrash() async {
        let process = LineProcess(executable: URL(filePath: "/nowhere/at/all"), arguments: [])
        #expect(await run(process) == [.ended(.couldNotStart)])
    }

    @Test func aProgramThatWasStoppedBeforeItStartedNeverRuns() async {
        let process = shell("echo no")
        process.stop()
        #expect(await run(process) == [.ended(.couldNotStart)])
    }

    @Test func stoppingEndsAProgramThatWaits() async {
        let process = shell("echo ready; exec sleep 30")
        process.start()
        var last: LineProcess.Event?
        for await event in process.events {
            if case .line = event { process.stop() }
            last = event
        }
        #expect(last == .ended(.killed(signal: SIGTERM)))
    }

    @Test func aProgramThatIgnoresTheRequestIsKilled() async {
        let process = shell("trap '' TERM; echo ready; while :; do sleep 0.05; done")
        process.start()
        var last: LineProcess.Event?
        for await event in process.events {
            if case .line = event { process.stop() }
            last = event
        }
        #expect(last == .ended(.killed(signal: SIGKILL)))
    }

    @Test func nobodyListeningMeansNobodyRunning() async throws {
        let process = shell("echo $$; exec sleep 30")
        process.start()
        let (pids, found) = AsyncStream<pid_t?>.makeStream()
        let reader = Task {
            for await event in process.events {
                if case .line(let line) = event { found.yield(pid_t(String(decoding: line, as: UTF8.self))) }
            }
            found.finish()
        }
        let pid = try #require(await pids.first { _ in true } ?? nil)
        reader.cancel()
        for _ in 0..<100 where kill(pid, 0) == 0 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(kill(pid, 0) == -1)
    }
}
