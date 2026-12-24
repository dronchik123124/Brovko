import Testing
@testable import LiveNotchCore

struct TitleCleanerTests {
    @Test(arguments: [
        ("Paper Lanterns (Official Music Video)", "Paper Lanterns"),
        ("Night Ferry (feat. Odd Compass) [2024 Remaster]", "Night Ferry"),
        ("Copper Birds - 2011 Remaster", "Copper Birds"),
        ("Copper Birds - Remastered 2011", "Copper Birds"),
        ("Mara Quill - Copper Birds | Official Video", "Mara Quill - Copper Birds"),
        ("Low Orchard [HD]", "Low Orchard"),
        ("Нічний пором (Офіційне відео)", "Нічний пором"),
        ("Нічний пором [Прем'єра кліпу 2024]", "Нічний пором"),
    ])
    func extrasGoAway(title: String, clean: String) {
        #expect(TitleCleaner.clean(title) == clean)
    }

    @Test(arguments: [
        "Paper Lanterns", "Paper Lanterns (Live)", "Video Games", "Shadow (Part 2)", "Defeat (Again)", "Ferry - Night Version",
        "(Official Video)", "The Clipper [Acoustic]", "",
    ])
    func theRestOfTheTitleStays(title: String) {
        #expect(TitleCleaner.clean(title) == title)
    }
}
