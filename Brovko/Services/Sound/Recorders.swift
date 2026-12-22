import CoreAudio
import Foundation

/// The apps that take sound in right now. A device alone cannot tell: a headset is one device
/// for both directions, and a call may use another microphone than the default one.
struct Recorders {
    private static let processes = AudioObject.Property(kAudioHardwarePropertyProcessObjectList)
    private static let isRecording = AudioObject.Property(kAudioProcessPropertyIsRunningInput)
    private static let microphone = AudioObject.Property(kAudioHardwarePropertyDefaultInputDevice)
    private static let isRunning = AudioObject.Property(kAudioDevicePropertyDeviceIsRunningSomewhere)

    /// The first versions of macOS 14 may not know the processes. There the default microphone has to do.
    private static let knowsProcesses = AudioObject.system.has(processes)

    /// After a change of this it is time for an `update`.
    static var source: AudioObject.Property { knowsProcesses ? processes : microphone }

    private var listeners: [AudioObject: AudioObjectListener] = [:]
    private(set) var isAnyoneRecording = false

    mutating func update(listen: (AudioObject, AudioObject.Property) -> AudioObjectListener) {
        let sign = Self.knowsProcesses ? Self.isRecording : Self.isRunning
        let watched = Self.knowsProcesses ? Self.otherProcesses : Set(AudioObject.system.objects(Self.microphone))
        for (object, listener) in listeners where !watched.contains(object) {
            listener.stop()
            listeners[object] = nil
        }
        for object in watched where listeners[object] == nil { listeners[object] = listen(object, sign) }
        isAnyoneRecording = watched.contains { $0.value(sign, like: UInt32(0)) == 1 }
    }

    mutating func stop() {
        for listener in listeners.values { listener.stop() }
        listeners = [:]
    }

    private static var otherProcesses: Set<AudioObject> {
        let process = AudioObject.Property(kAudioProcessPropertyPID)
        return Set(AudioObject.system.objects(processes)).filter { $0.value(process, like: pid_t(0)) != getpid() }
    }
}
