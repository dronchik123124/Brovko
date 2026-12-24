import Testing
@testable import LiveNotchCore

struct BrowserTabTests {
    @Test(arguments: [
        (["Mail", "Paper Boats - Video Site", "News"], 1),
        (["(3) Paper  boats - Video Site", "News"], 0),
        // The exact title wins over the ones that only begin with it
        (["Paper Boats live - Video Site", "Paper Boats"], 1),
        (["Search: paper boats", "News"], 0),
    ])
    func theTabIsFoundByItsTitle(tabs: [String], expected: Int) {
        #expect(BrowserTab.match("Paper Boats", among: tabs) == expected)
    }

    @Test func aWrongLinkIsWorseThanNone() {
        #expect(BrowserTab.match("Paper Boats", among: ["Paper Boats - One", "Paper Boats - Two"]) == nil)
        #expect(BrowserTab.match("Paper Boats", among: ["News"]) == nil)
        #expect(BrowserTab.match("Up", among: ["Up"]) == nil)
        #expect(BrowserTab.match("Paper Boats", among: []) == nil)
    }
}
