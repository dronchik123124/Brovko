import Foundation

/// Puts the helper into a place that does not move. Inside the app it would be lost as soon as somebody
/// moves the app, and each session would complain about it.
struct HookHelper {
    let folder: AgentFolder

    var isInstalled: Bool { FileManager.default.isExecutableFile(atPath: folder.helper.path(percentEncoded: false)) }

    /// Also brings an older copy up to date.
    func install() throws {
        guard let source = Bundle.main.url(forAuxiliaryExecutable: AgentFolder.helperName) else { throw CocoaError(.fileNoSuchFile) }
        try folder.prepare()
        // Written anew instead of copied, or the mark of a downloaded file would come along and macOS might not run it
        let data = try Data(contentsOf: source)
        guard (try? Data(contentsOf: folder.helper)) != data || !isInstalled else { return }
        let fresh = folder.helper.appendingPathExtension("new")
        try data.write(to: fresh)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: fresh.path(percentEncoded: false))
        guard rename(fresh.path(percentEncoded: false), folder.helper.path(percentEncoded: false)) == 0 else { throw POSIXError(.EIO) }
        warmUp()
    }

    func remove() { try? FileManager.default.removeItem(at: folder.helper) }

    /// macOS checks a new program when it runs for the first time, and that takes a third of a second.
    private func warmUp() {
        let process = Process()
        process.executableURL = folder.helper
        process.environment = [:]
        process.standardInput = FileHandle.nullDevice
        try? process.run()
    }
}
