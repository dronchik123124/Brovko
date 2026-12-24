import Foundation
import Testing
@testable import LiveNotchCore

struct UpdateTests {
    private static let day = 86400.0

    private func answer(
        _ tag: String, page: String = "https://github.com/dronchik123124/LiveNotch/releases/tag/v1.2.0", status: Int = 200, more: String = ""
    ) -> ReleaseAnswer {
        ReleaseAnswer(status: status, data: Data(#"{"tag_name": "\#(tag)", "html_url": "\#(page)"\#(more)}"#.utf8))
    }

    private func release(_ version: String) throws -> Release {
        Release(version: try #require(AppVersion(version)), page: Repository.releases)
    }

    @Test func understandsTheLatestRelease() throws {
        guard case .newest(let release) = answer("v1.2.0", more: #", "draft": false, "prerelease": false, "name": "Live Notch 1.2.0""#) else {
            Issue.record("no release")
            return
        }
        #expect(release.version == AppVersion("1.2.0"))
        #expect(release.page.absoluteString == "https://github.com/dronchik123124/LiveNotch/releases/tag/v1.2.0")
    }

    @Test func knowsThatNothingIsPublishedYet() {
        #expect(ReleaseAnswer(status: 404, data: Data(#"{"message": "Not Found"}"#.utf8)) == .nothingPublished)
    }

    @Test func doesNotGuess() {
        #expect(answer("nightly") == .unclear)
        #expect(answer("v1.2.0", status: 403) == .unclear)
        #expect(answer("v1.2.0", more: #", "draft": true"#) == .unclear)
        #expect(answer("v1.2.0", more: #", "prerelease": true"#) == .unclear)
        #expect(ReleaseAnswer(status: 200, data: Data("<html>".utf8)) == .unclear)
    }

    @Test(arguments: [
        "https://example.com/dronchik123124/LiveNotch/releases/tag/v1.2.0",
        "http://github.com/dronchik123124/LiveNotch/releases/tag/v1.2.0",
        "https://github.com/dronchik123124/LiveNotch.evil/releases/tag/v1.2.0",
        "https://github.com/dronchik123124/LiveNotch/releases.evil",
        "file:///Applications",
    ])
    func opensOnlyOurPages(page: String) {
        #expect(answer("v1.2.0", page: page) == .unclear)
    }

    @Test func tellsOnlyAboutNewerVersions() throws {
        var memory = UpdateMemory()
        let current = try #require(AppVersion("1.9.0"))
        #expect(memory.update(from: current) == nil)
        memory.receive(.newest(try release("1.9.0")), at: 0)
        #expect(memory.update(from: current) == nil)
        memory.receive(.newest(try release("1.10.0")), at: 1)
        #expect(memory.update(from: current)?.version.description == "1.10.0")
        // Taken back by its author
        memory.receive(.nothingPublished, at: 2)
        #expect(memory.update(from: current) == nil)
    }

    @Test func keepsWhatItKnowsWhenGitHubDoesNotAnswer() throws {
        var memory = UpdateMemory()
        memory.receive(.newest(try release("2.0.0")), at: 100)
        let isAnswered = memory.receive(.unclear, at: 200)
        #expect(!isAnswered)
        #expect(memory.checkedAt == 100)
        #expect(memory.newest?.version == AppVersion("2.0.0"))
    }

    @Test func asksOnceADay() {
        var memory = UpdateMemory()
        #expect(memory.wait(at: 1000) == 20)
        memory.receive(.nothingPublished, at: 1000)
        #expect(memory.wait(at: 1000) == Self.day)
        #expect(memory.wait(at: 1000 + Self.day - 60) == 60)
        #expect(memory.wait(at: 1000 + 3 * Self.day) == 20)
    }

    @Test func triesAgainInAnHourWithoutANetwork() {
        var memory = UpdateMemory()
        memory.receive(.unclear, at: 1000)
        #expect(memory.wait(at: 1000) == 3600)
        memory.receive(.nothingPublished, at: 5000)
        memory.receive(.unclear, at: 5000 + Self.day)
        #expect(memory.wait(at: 5000 + Self.day) == 3600)
    }

    @Test func aClockSetBackDoesNotStopTheQuestions() {
        var memory = UpdateMemory()
        memory.receive(.nothingPublished, at: 900 * Self.day)
        #expect(memory.wait(at: Self.day) == Self.day)
    }

    @Test func remembersEverythingAfterARestart() throws {
        var memory = UpdateMemory()
        memory.receive(.newest(try release("1.2.3")), at: 77)
        #expect(try JSONDecoder().decode(UpdateMemory.self, from: JSONEncoder().encode(memory)) == memory)
    }

    @Test func linksLeadToTheRepository() {
        for form in Repository.Form.allCases {
            #expect(Repository.form(form).absoluteString == "https://github.com/dronchik123124/LiveNotch/issues/new?template=\(form.rawValue)")
        }
        #expect(Repository.guide(language: "uk").lastPathComponent == "README-ua.md")
        #expect(Repository.guide(language: "en").lastPathComponent == "README.md")
    }

    @Test func everyFormExists() {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for form in Repository.Form.allCases {
            #expect(FileManager.default.fileExists(atPath: root.appending(path: ".github/ISSUE_TEMPLATE/\(form.rawValue)").path))
        }
    }
}
