import Foundation

/// A published version of Live Notch.
public struct Release: Codable, Equatable, Sendable {
    public var version: AppVersion
    /// The page with the notes and the download.
    public var page: URL

    public init(version: AppVersion, page: URL) {
        self.version = version
        self.page = page
    }
}

/// What GitHub says when it is asked for the latest release.
public enum ReleaseAnswer: Equatable, Sendable {
    case newest(Release)
    case nothingPublished
    case unclear

    private struct Content: Decodable {
        var tag_name: String
        var html_url: URL
        var draft: Bool?
        var prerelease: Bool?
    }

    public init(status: Int, data: Data) {
        guard status != 404 else { self = .nothingPublished; return }
        guard
            status == 200,
            let content = try? JSONDecoder().decode(Content.self, from: data),
            content.draft != true, content.prerelease != true,
            let version = AppVersion(content.tag_name),
            // The person is going to open this page, so it has to be ours
            content.html_url.absoluteString.hasPrefix(Repository.releases.absoluteString + "/")
        else { self = .unclear; return }
        self = .newest(Release(version: version, page: content.html_url))
    }
}
