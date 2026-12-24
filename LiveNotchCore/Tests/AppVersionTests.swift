import Testing
@testable import LiveNotchCore

struct AppVersionTests {
    @Test(arguments: [("1.2.3", "1.2.3"), ("v0.1.0", "0.1.0"), ("2", "2.0.0"), ("1.4", "1.4.0")])
    func parses(text: String, expected: String) {
        #expect(AppVersion(text)?.description == expected)
    }

    @Test(arguments: ["", "v", "1.", "1.2.3.4", "1.x", "-1.0", "1.0-beta"])
    func rejectsMalformedText(text: String) {
        #expect(AppVersion(text) == nil)
    }

    @Test func comparesNumbersNotText() throws {
        let older = try #require(AppVersion("1.9.0"))
        let newer = try #require(AppVersion("1.10.0"))
        #expect(older < newer)
    }
}
