import Foundation
import Testing
@testable import LiveNotchCore

struct MarkdownBlockTests {
    @Test func readsWhatTheNoticesUse() {
        let text = """
        # Title

        One line
        and its end.

        ## Part
        - first
        - second
        After the list.

        ```
        code  keeps

          its shape
        ```
        """
        #expect(MarkdownBlock.read(text) == [
            .heading("Title", level: 1), .paragraph("One line and its end."), .heading("Part", level: 2), .item("first"), .item("second"),
            .paragraph("After the list."), .code("code  keeps\n\n  its shape"),
        ])
    }

    @Test func losesNothingWithoutTheLastFence() {
        #expect(MarkdownBlock.read("```\nabc") == [.code("abc")])
        #expect(MarkdownBlock.read("") == [])
    }

    @Test func everyAuthorIsInTheNotices() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let blocks = MarkdownBlock.read(try String(contentsOf: root.appending(path: "THIRD_PARTY_NOTICES.md"), encoding: .utf8))
        let words = blocks.map { "\($0)" }.joined()
        for author in ["Jonas van den Berg", "helaersmorgane", "Lars Gonikman", "molignanoantonio12", "CC BY 4.0"] { #expect(words.contains(author)) }
        #expect(blocks.contains { if case .code(let text) = $0 { text.contains("BSD 3-Clause") } else { false } })
    }
}
