import LiveNotchCore
import Foundation
import Observation

/// Connects Live Notch to Claude Code: shows what will change in its settings file, changes it and takes it back.
/// The file is only ever changed after a click of the person.
@MainActor
@Observable
final class HookConnection {
    enum State: Equatable {
        case unknown
        /// There is no folder of Claude Code on this Mac.
        case missing
        case disconnected
        case connected
        /// Connected, but this version of Live Notch or of Claude Code wants other hooks.
        case outdated
        case unreadable
    }

    private(set) var state = State.unknown
    var isConnected: Bool { state == .connected || state == .outdated }
    /// The hooks are there or will be there, but the settings of Claude Code turn all of them off.
    private(set) var areHooksOff = false
    /// The oldest Claude Code here, if it is too old to report Esc.
    private(set) var oldVersion: ClaudeVersion?
    /// What the person has to agree to before anything is written.
    private(set) var preview: String?
    private(set) var hasFailed = false
    /// The helper is in its place, so there may be something to hear.
    private(set) var isListening = false

    @ObservationIgnored let folder = AgentFolder()
    @ObservationIgnored private let claude: URL
    @ObservationIgnored private let hooks: HookFile
    @ObservationIgnored private let helper: HookHelper
    @ObservationIgnored private var events: [HookEvent] = []

    private static let managed = URL(filePath: "/Library/Application Support/ClaudeCode/managed-settings.json")
    private static let backupLimit = 10
    private static let newFile = Data("{\n}\n".utf8)

    init() {
        claude = Self.claudeFolder
        hooks = HookFile(helper: folder.helperInHome, oldHelper: folder.oldHelperInHome)
        helper = HookHelper(folder: folder)
        isListening = helper.isInstalled
        guard isListening else { return }
        do { try helper.install() } catch { Log.agents.error("The helper stays old: \(error, privacy: .public)") }
    }

    private static var claudeFolder: URL {
        #if DEBUG
        // A test copy should not come near the real settings
        if let folder = UserDefaults.standard.string(forKey: "claudeFolder") { return URL(filePath: folder) }
        #endif
        return URL.homeDirectory.appending(path: ".claude")
    }

    /// A link is followed, because people keep such files in another folder.
    private var file: URL { claude.appending(path: "settings.json").resolvingSymlinksInPath() }

    func check() {
        let versions = ClaudeInstalls.versions()
        events = HookEvent.supported(by: versions)
        oldVersion = events.contains(.interrupt) ? nil : versions.min()
        guard FileManager.default.fileExists(atPath: claude.path(percentEncoded: false)) else {
            state = .missing
            return
        }
        do {
            let data = try read()
            areHooksOff = [data, try? Data(contentsOf: Self.managed)].compactMap(\.self).contains(where: HookFile.hasHooksTurnedOff)
            if try hooks.connectedEvents(in: data).isEmpty {
                state = .disconnected
            } else {
                state = try hooks.isUpToDate(with: events, in: data) ? .connected : .outdated
            }
        } catch {
            state = .unreadable
        }
        if state != .disconnected, state != .outdated { preview = nil }
    }

    func prepare() {
        check()
        if state == .disconnected || state == .outdated { preview = hooks.preview(of: events) }
    }

    func cancel() { preview = nil }

    func connect() {
        guard preview != nil else { return }
        attempt {
            try helper.install()
            try change { try hooks.connecting(events, in: $0) }
            isListening = true
        }
    }

    func disconnect() {
        attempt {
            try change { try hooks.disconnecting($0) }
            helper.remove()
            isListening = false
        }
    }

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
            hasFailed = false
        } catch {
            hasFailed = true
            Log.agents.error("The settings of Claude Code stay as they were: \(error, privacy: .public)")
        }
        preview = nil
        check()
    }

    private func read() throws -> Data {
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { return Self.newFile }
        return try Data(contentsOf: file)
    }

    private func change(_ edit: (Data) throws -> Data) throws {
        // Claude Code writes into the same file, and its change should not get lost
        for _ in 0..<3 {
            let old = try read()
            let new = try edit(old)
            guard new != old else { return }
            let exists = FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
            if exists { try backUp(old) }
            let fresh = file.deletingLastPathComponent().appending(path: ".settings.json.livenotch")
            // When all goes well, it has another name by then
            defer { try? FileManager.default.removeItem(at: fresh) }
            try create(fresh, with: new)
            if exists, let mode = try FileManager.default.attributesOfItem(atPath: file.path(percentEncoded: false))[.posixPermissions] {
                try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: fresh.path(percentEncoded: false))
            }
            guard try read() == old else { continue }
            guard rename(fresh.path(percentEncoded: false), file.path(percentEncoded: false)) == 0 else { throw POSIXError(.EIO) }
            return
        }
        throw CocoaError(.fileWriteUnknown)
    }

    /// Only this user can read it from the first moment on, and `Data.write` does not promise that.
    private func create(_ file: URL, with data: Data) throws {
        // One may be left from a crash
        try? FileManager.default.removeItem(at: file)
        let descriptor = open(file.path(percentEncoded: false), O_WRONLY | O_CREAT | O_EXCL, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        try handle.write(contentsOf: data)
        try handle.close()
    }

    /// The settings may hold keys, so only this user can read the copies.
    private func backUp(_ data: Data) throws {
        try folder.prepare()
        let time = Date.now.formatted(.verbatim(
            "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)",
            locale: Locale(identifier: "en_US_POSIX"), timeZone: .current, calendar: Calendar(identifier: .gregorian)
        ))
        let copy = folder.backups.appending(path: "settings-\(time).json")
        try data.write(to: copy, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: copy.path(percentEncoded: false))
        let copies = try FileManager.default.contentsOfDirectory(at: folder.backups, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("settings-") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for old in copies.dropLast(Self.backupLimit) { try? FileManager.default.removeItem(at: old) }
    }
}
