import Testing
@testable import LiveNotchCore

struct ClaudeVersionTests {
    @Test(arguments: [
        ("2.1.322", ClaudeVersion(2, 1, 322)), ("anthropic.claude-code-2.1.251-darwin-arm64", ClaudeVersion(2, 1, 251)),
        ("claude", nil), ("2.1", nil), ("1.2.3.4", nil), ("99999999999999999999.1.1", nil),
    ])
    func findsTheVersionInAName(name: String, version: ClaudeVersion?) {
        #expect(ClaudeVersion(in: name) == version)
    }

    @Test func newEventsWaitForTheOldestInstalledVersion() {
        let old = ClaudeVersion(2, 1, 322), new = ClaudeVersion(2, 1, 354)
        #expect(!HookEvent.supported(by: [new, old]).contains(.interrupt))
        #expect(HookEvent.supported(by: [new]) == HookEvent.allCases)
        #expect(HookEvent.supported(by: []) == HookEvent.allCases.filter { $0 != .interrupt })
        #expect(ClaudeVersion(2, 1, 9) < ClaudeVersion(2, 1, 10))
        #expect(ClaudeVersion(2, 1, 9) < ClaudeVersion(2, 2, 0))
    }
}
