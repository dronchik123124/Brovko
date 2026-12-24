import LiveNotchCore
import Foundation

/// Finds the address of the tab that plays. It reads the titles of the tabs and the address of only one of them.
/// Nothing is kept or written to the log.
enum BrowserScripting {
    private static let queue = DispatchQueue(label: "LiveNotch.scripting.browser", qos: .userInitiated)

    static func address(of title: String, in app: String) async throws -> URL? {
        guard let browser = ScriptedBrowser(app: app) else { return nil }
        return try await withCheckedThrowingContinuation { continuation in
            queue.async { continuation.resume(with: Result { try find(title, in: browser, ScriptTarget(app: app)) }) }
        }
    }

    private static func find(_ title: String, in browser: ScriptedBrowser, _ app: ScriptTarget) throws -> URL? {
        var places: [(window: Int, tab: Int, title: String)] = []
        let windows = try app.get(Specifier.property("pidx", of: Specifier.every("cwin"))).items.count
        for index in 1..<windows + 1 {
            let window = Specifier.element("cwin", index)
            // Private windows are left out before a single title is read. Safari does not tell which ones are private
            if browser == .chromium, (try? app.get(Specifier.property("mode", of: window)))?.stringValue != "normal" { continue }
            // A window without tabs, such as the settings of Safari, answers with an error
            let every = browser == .safari ? Specifier.every("bTab", of: window) : Specifier.every("CrTb", of: window)
            guard let names = try? app.get(Specifier.property("pnam", of: every)) else { continue }
            places += names.items.enumerated().map { (index, $0.offset + 1, $0.element.stringValue ?? "") }
        }
        guard let match = BrowserTab.match(title, among: places.map(\.title)) else { return nil }

        let place = places[match]
        let window = Specifier.element("cwin", place.window)
        let tab = browser == .safari ? Specifier.element("bTab", place.tab, of: window) : Specifier.element("CrTb", place.tab, of: window)
        let address = try app.get(browser == .safari ? Specifier.property("pURL", of: tab) : Specifier.property("URL ", of: tab)).stringValue
        // Another window may have come to the front in between, and the numbers go from front to back
        guard try app.get(Specifier.property("pnam", of: tab)).stringValue == place.title else { return nil }
        return address.flatMap(URL.init(string:)).flatMap { ["http", "https"].contains($0.scheme) ? $0 : nil }
    }
}
