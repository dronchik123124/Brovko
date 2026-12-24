import Foundation

/// When the app may listen to the sound at all. macOS shows the purple dot all this time.
public struct LiveWaveConditions: Equatable, Sendable {
    public var isEnabled = false
    public var isPlaying = false
    public var isVisible = false
    public var isAwake = true
    public var reduceMotion = false

    public init() {}

    public var wantsSound: Bool { isEnabled && isPlaying && isVisible && isAwake && !reduceMotion }
}

/// A refused permission is no error for CoreAudio: the sound arrives, but every sample is zero.
public enum LiveWaveVerdict: Equatable, Sendable {
    /// Too early to tell, or a silence that will pass. The imitated wave goes on meanwhile.
    case waiting
    case sound
    /// The player plays, and nothing but zeros has ever arrived. Show the imitated wave.
    case nothing

    public static let patience = 3.0

    /// - Parameters:
    ///   - wasHeard: whether any sound has come before this start. Then macOS does let us listen.
    ///   - isOutputRunning: whether the player is really sending sound to a device. Asked only when it matters.
    public init(_ snapshot: WaveSnapshot, sinceStart: Double, wasHeard: Bool, isOutputRunning: @autoclosure () -> Bool) {
        let isAllowed = wasHeard || snapshot.hasHeard
        if snapshot.hasHeard, snapshot.silentSeconds < Self.patience {
            self = .sound
        } else if !isAllowed, max(snapshot.silentSeconds, snapshot.heardSeconds == 0 ? sinceStart : 0) >= Self.patience, isOutputRunning() {
            self = .nothing
        } else {
            self = .waiting
        }
    }
}

/// One process CoreAudio knows about.
public struct AudioProcess: Equatable, Sendable {
    public var object: UInt32
    public var pid: Int32
    public var bundleID: String?
    /// The app macOS holds responsible for this process, if it is another one.
    public var responsiblePID: Int32?
    public var isPlaying: Bool

    public init(object: UInt32, pid: Int32, bundleID: String?, responsiblePID: Int32? = nil, isPlaying: Bool = false) {
        self.object = object
        self.pid = pid
        self.bundleID = bundleID
        self.responsiblePID = responsiblePID
        self.isPlaying = isPlaying
    }
}

/// The app the music comes from, the way the media source describes it.
public struct SoundSource: Equatable, Sendable {
    public var bundleID: String
    /// The process that plays. For Safari it is a helper, for the rest usually the app itself.
    public var pid: Int32?
    /// Every running copy of the app.
    public var appPIDs: Set<Int32>

    public init(bundleID: String, pid: Int32? = nil, appPIDs: Set<Int32> = []) {
        self.bundleID = bundleID
        self.pid = pid
        self.appPIDs = appPIDs
    }

    /// Browsers play from a helper: Safari from `com.apple.WebKit.GPU`, which other apps with web pages
    /// have as well, and Chrome from `com.google.Chrome.helper`.
    public func processes(among all: [AudioProcess]) -> [AudioProcess] {
        let own = all.filter { process in
            if process.pid == pid || appPIDs.contains(process.pid) { return true }
            if let responsible = process.responsiblePID, appPIDs.contains(responsible) { return true }
            guard let id = process.bundleID else { return false }
            return id == bundleID || id.hasPrefix(bundleID + ".")
        }
        let playing = own.filter(\.isPlaying)
        return playing.isEmpty ? own : playing
    }
}
