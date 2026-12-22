import Foundation

/// The parts of an .xcstrings file the tests need.
struct StringCatalog: Decodable {
    struct Unit: Decodable {
        var state: String
        var value: String
    }

    struct Variations: Decodable {
        var plural: [String: Localization]?
    }

    struct Localization: Decodable {
        var stringUnit: Unit?
        var variations: Variations?
        var substitutions: [String: Localization]?

        var units: [Unit] {
            (stringUnit.map { [$0] } ?? [])
                + (variations?.plural ?? [:]).values.flatMap(\.units)
                + (substitutions ?? [:]).values.flatMap(\.units)
        }

        var pluralForms: [Set<String>] {
            ([variations?.plural] + (substitutions ?? [:]).values.map { $0.variations?.plural })
                .compactMap { $0.map { Set($0.keys) } }
        }
    }

    struct Entry: Decodable {
        var extractionState: String?
        var shouldTranslate: Bool?
        var localizations: [String: Localization]?
    }

    var strings: [String: Entry]

    init(_ url: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    /// Argument types in order: "%1$@ %2$lld%%" gives ["@", "lld"].
    static func arguments(in text: String) -> [String] {
        let pattern = /%(?:(\d+)\$)?[-+ 0#]*\d*(?:\.\d+)?(@|lld|llu|ld|lu|lf|d|u|f|arg)/
        var found: [(position: Int, type: String)] = []
        for match in text.replacing("%%", with: "").matches(of: pattern) {
            found.append((match.1.flatMap { Int($0) } ?? found.count + 1, String(match.2)))
        }
        return found.sorted { $0.position < $1.position }.map(\.type)
    }

    func problems(language: String, pluralForms: Set<String>) -> [String] {
        strings.sorted { $0.key < $1.key }.filter { $0.value.shouldTranslate != false }.flatMap { key, entry -> [String] in
            var found = entry.extractionState == "stale" ? ["no longer in the code: \(key)"] : []
            guard let text = entry.localizations?[language], !text.units.isEmpty else {
                return found + ["no \(language): \(key)"]
            }
            found += text.units.filter { $0.state != "translated" || $0.value.isEmpty }.map { _ in "not finished: \(key)" }
            found += text.pluralForms.filter { !pluralForms.isSubset(of: $0) }.map { _ in "a plural form is missing: \(key)" }
            if text.substitutions == nil {
                let expected = Self.arguments(in: key.contains("%") ? key : entry.localizations?["en"]?.stringUnit?.value ?? key)
                found += text.units.filter { Self.arguments(in: $0.value) != expected }.map { "arguments differ: \(key) -> \($0.value)" }
            }
            return found
        }
    }
}
