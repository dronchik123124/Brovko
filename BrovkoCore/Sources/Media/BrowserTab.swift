import Foundation

/// The browsers that tell a script about their tabs.
public enum ScriptedBrowser: Equatable, Sendable {
    case safari
    /// Chrome and the ones made from it. They took over its scripting dictionary.
    case chromium

    public init?(app: String) {
        switch app {
        case "com.apple.Safari", "com.apple.SafariTechnologyPreview": self = .safari
        case "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary", "org.chromium.Chromium",
             "com.brave.Browser", "com.microsoft.edgemac", "com.vivaldi.Vivaldi": self = .chromium
        default: return nil
        }
    }
}

/// Finds out which tab plays when only the titles are known.
public enum BrowserTab {
    /// The only tab with the title of the track. Two that fit are as bad as none: a wrong link is worse than no link.
    public static func match(_ title: String, among tabs: [String]) -> Int? {
        let wanted = simplify(title)
        guard wanted.count >= 3 else { return nil }
        let names = tabs.map(simplify)
        for fits in [{ $0 == wanted }, { $0.hasPrefix(wanted) }, { $0.contains(wanted) }] as [(String) -> Bool] {
            let found = names.indices.filter { fits(names[$0]) }
            if !found.isEmpty { return found.count == 1 ? found[0] : nil }
        }
        return nil
    }

    /// Drops the case, extra spaces and the "(3)" that a site puts in front for unread messages.
    private static func simplify(_ title: String) -> String {
        title.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
            .replacing(/^\s*\(\d+\+?\)\s*/, with: "")
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
