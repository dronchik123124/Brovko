import AppKit
import LiveNotchCore

/// Finds the versions of Claude Code on this Mac without starting any of them.
/// They all share one settings file, so the oldest one decides which events can be asked for.
enum ClaudeInstalls {
    static func versions(home: URL = .homeDirectory) -> [ClaudeVersion] {
        commands(home: home).compactMap(version(of:)) + desktop(home: home) + editors(home: home)
    }

    private static func commands(home: URL) -> [URL] {
        let folders = [
            home.appending(path: ".local/bin"), home.appending(path: ".claude/local"), home.appending(path: ".npm-global/bin"),
            home.appending(path: ".bun/bin"), URL(filePath: "/opt/homebrew/bin"), URL(filePath: "/usr/local/bin"),
        ] + contents(of: home.appending(path: ".nvm/versions/node")).map { $0.appending(path: "bin") }
        return folders.map { $0.appending(path: "claude") }.filter { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
    }

    /// The command is a link. Either the place it leads to is named after the version, or a package file lies near it.
    private static func version(of command: URL) -> ClaudeVersion? {
        var place = command.resolvingSymlinksInPath()
        for _ in 0..<4 {
            if let version = ClaudeVersion(in: place.lastPathComponent) { return version }
            place.deleteLastPathComponent()
            if let version = packageVersion(in: place) { return version }
        }
        return nil
    }

    private static func packageVersion(in folder: URL) -> ClaudeVersion? {
        struct Package: Decodable {
            var name: String
            var version: String
        }
        guard
            let data = try? Data(contentsOf: folder.appending(path: "package.json")),
            let package = try? JSONDecoder().decode(Package.self, from: data), package.name == "@anthropic-ai/claude-code"
        else { return nil }
        return ClaudeVersion(in: package.version)
    }

    /// The desktop app keeps a copy of its own and updates it by itself, so only the newest one runs.
    private static func desktop(home: URL) -> [ClaudeVersion] {
        let support = home.appending(path: "Library/Application Support/Claude")
        let copies = contents(of: support.appending(path: "claude-code")) + contents(of: support.appending(path: "claude-code-fixed"))
        let versions = copies.flatMap { copy in
            [ClaudeVersion(in: copy.lastPathComponent)] + contents(of: copy).map(bundleVersion)
        }
        return [versions.compactMap(\.self).max()].compactMap(\.self)
    }

    private static func bundleVersion(of app: URL) -> ClaudeVersion? {
        guard app.pathExtension == "app" else { return nil }
        let info = NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist"))
        return (info?["CFBundleShortVersionString"] as? String).flatMap(ClaudeVersion.init(in:))
    }

    /// Old copies of an extension stay on the disk, and extensions stay after their editor.
    private static func editors(home: URL) -> [ClaudeVersion] {
        let editors = [(".vscode", "com.microsoft.VSCode"), (".cursor", "com.todesktop.230313mzl4w4u92"), (".windsurf", "com.exafunction.windsurf")]
        return editors.compactMap { folder, app in
            guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) != nil else { return nil }
            return contents(of: home.appending(path: folder).appending(path: "extensions"))
                .filter { $0.lastPathComponent.hasPrefix("anthropic.claude-code-") }
                .compactMap { ClaudeVersion(in: $0.lastPathComponent) }
                .max()
        }
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }
}
