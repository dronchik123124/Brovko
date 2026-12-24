import Foundation
import Testing

struct LocalizationTests {
    private final class Marker {}

    private static let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let app = root.appending(path: "LiveNotch")
    private static let catalog = app.appending(path: "Resources/Localizable.xcstrings")

    @Test func everyTextIsInUkrainian() throws {
        let catalog = try StringCatalog(Self.catalog)
        #expect(!catalog.strings.isEmpty)
        #expect(catalog.problems(language: "uk", pluralForms: ["one", "few", "many", "other"]) == [])
    }

    @Test func whatMacOSShowsAboutPermissionsIsTheSameEverywhere() throws {
        let catalog = try StringCatalog(Self.app.appending(path: "Resources/InfoPlist.xcstrings"))
        #expect(catalog.problems(language: "uk", pluralForms: []) == [])
        let plist = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: Self.root.appending(path: "Config/Info.plist")), format: nil
        ) as? [String: Any]
        let texts = (plist ?? [:]).filter { $0.key.hasSuffix("UsageDescription") }.compactMapValues { $0 as? String }
        #expect(texts == catalog.strings.compactMapValues { $0.localizations?["en"]?.stringUnit?.value })
        #expect(!texts.isEmpty)
    }

    @Test func pluralsExistInEnglishToo() throws {
        let missing = try StringCatalog(Self.catalog).strings.filter { _, entry in
            entry.localizations?["uk"]?.pluralForms.isEmpty == false
                && entry.localizations?["en"]?.pluralForms.contains { $0.isSuperset(of: ["one", "other"]) } != true
        }
        #expect(missing.keys.sorted() == [])
    }

    @Test func catalogMatchesTheCode() throws {
        struct Extracted: Decodable {
            struct Item: Decodable { var key: String }
            var tables: [String: [Item]]
        }
        let products = Bundle(for: Marker.self).bundleURL.deletingLastPathComponent()
        let objects = products.deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Intermediates.noindex/LiveNotch.build/\(products.lastPathComponent)/LiveNotch.build/Objects-normal")
        let files = Self.files(in: objects, withExtension: "stringsdata")
        try #require(!files.isEmpty)
        let used = try Set(files.flatMap { file in
            try JSONDecoder().decode(Extracted.self, from: Data(contentsOf: file)).tables["Localizable", default: []].map(\.key)
        })
        let known = Set(try StringCatalog(Self.catalog).strings.keys)
        #expect(used.subtracting(known).sorted() == [], "run scripts/strings.sh")
        #expect(known.subtracting(used).sorted() == [], "run scripts/strings.sh and delete what is left")
    }

    @Test func nothingGoesAroundTheLocalizer() throws {
        let banned = /String\(\s*localized:|NSLocalizedString|LocalizedStringKey|AttributedString\(\s*localized:/
        let found = try Self.files(in: Self.app, withExtension: "swift")
            .filter { $0.lastPathComponent != "Localizer.swift" }
            .filter { try String(contentsOf: $0, encoding: .utf8).contains(banned) }
        #expect(found.map(\.lastPathComponent) == [])
    }

    private static func files(in folder: URL, withExtension type: String) -> [URL] {
        let all = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL]
        return (all ?? []).filter { $0.pathExtension == type }
    }
}
