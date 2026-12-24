import Foundation

/// Finds the link to a video call. macOS does not say where it is, and every service writes it somewhere else.
public enum JoinLink {
    /// The host with all its subdomains, and how the path of a call begins there. The same sites have help pages and phone numbers too.
    private static let services: [(host: String, paths: [String])] = [
        ("zoom.us", ["/j/", "/my/", "/w/", "/s/", "/wc/"]),
        ("zoomgov.com", ["/j/", "/my/", "/w/", "/s/", "/wc/"]),
        ("meet.google.com", ["/"]),
        ("teams.microsoft.com", ["/l/meetup-join/", "/meet/"]),
        ("teams.live.com", ["/meet/"]),
        ("webex.com", ["/meet/", "/join/", "/wbxmjs/", "/webappng/", "/m/"]),
        ("facetime.apple.com", ["/join"]),
        ("app.slack.com", ["/huddle/"]),
        ("meet.jit.si", ["/"]),
        ("whereby.com", ["/"]),
        ("meet.goto.com", ["/"]),
        ("chime.aws", ["/"])
    ]

    /// Looks through the texts in the given order.
    public static func find(in texts: [String?]) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        for text in texts.compactMap(\.self) {
            let links = detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap(\.url)
            if let link = links.first(where: isCall) { return link }
        }
        return nil
    }

    static func isCall(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", url.user == nil, let host = url.host()?.lowercased() else { return false }
        let path = url.path()
        func isAt(_ site: String) -> Bool { host == site || host.hasSuffix("." + site) }
        // The usual invitation to Webex begins with the name of the company, so only the end of its path is known
        if isAt("webex.com"), path.hasSuffix("/j.php") { return true }
        return services.contains { service in
            isAt(service.host) && service.paths.contains { path.hasPrefix($0) && (path.count > $0.count || $0 == "/join") }
        }
    }
}
