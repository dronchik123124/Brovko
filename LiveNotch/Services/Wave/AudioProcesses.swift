import LiveNotchCore
import CoreAudio

/// Which processes play sound. Reading this needs no permission.
enum AudioProcesses {
    static let list = AudioObject.Property(kAudioHardwarePropertyProcessObjectList)
    private static let pid = AudioObject.Property(kAudioProcessPropertyPID)
    private static let bundle = AudioObject.Property(kAudioProcessPropertyBundleID)
    private static let isRunningOutput = AudioObject.Property(kAudioProcessPropertyIsRunningOutput)

    static func all() -> [AudioProcess] {
        AudioObject.system.objects(list).compactMap { object in
            guard let pid = object.value(pid, like: pid_t(-1)), pid > 0 else { return nil }
            return AudioProcess(
                object: object.id, pid: pid, bundleID: object.string(bundle).flatMap { $0.isEmpty ? nil : $0 },
                responsiblePID: ResponsibleProcess.of(pid), isPlaying: isPlaying(object.id)
            )
        }
    }

    static func isPlaying(_ id: AudioObjectID) -> Bool { AudioObject(id: id).value(isRunningOutput, like: UInt32(0)) == 1 }
}
