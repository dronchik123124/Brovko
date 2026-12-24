import Foundation

/// The folder with the helper, its socket and the copies of the settings of Claude Code.
/// A test copy of the app has another name and so a folder of its own.
struct AgentFolder {
    let url: URL
    /// The same place counted from the home folder, the way it is written into the hooks.
    let pathInHome: String

    init() {
        let name = Bundle.main.bundleIdentifier?.split(separator: ".").last.map(String.init) ?? "Brovko"
        pathInHome = "Library/Application Support/\(name)"
        url = URL.homeDirectory.appending(path: pathInHome)
    }

    /// Only this user may look inside.
    func prepare() throws {
        for folder in [url, helper.deletingLastPathComponent(), backups] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path(percentEncoded: false))
        }
    }

    static let helperName = "brovko-hook"
    var helper: URL { url.appending(path: "bin").appending(path: Self.helperName) }
    var helperInHome: String { "\(pathInHome)/bin/\(Self.helperName)" }
    var backups: URL { url.appending(path: "Backups") }
}
