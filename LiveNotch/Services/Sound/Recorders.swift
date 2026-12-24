import CoreAudio
import Foundation

/// The apps that take sound in right now. A device alone cannot tell: a headset is one device
/// for both directions, and a call may use another microphone than the default one.
struct Recorders {
    private static let processes = AudioObject.Property(kAudioHardwarePropertyProcessObjectList)
    private static let isRecording = AudioObject.Property(kAudioProcessPropertyIsRunningInput)
    private static let isBusy = AudioObject.Property(kAudioProcessPropertyIsRunning)
    private static let devices = AudioObject.Property(kAudioHardwarePropertyDevices)
    private static let inputs = AudioObject.Property(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeInput)
    private static let microphone = AudioObject.Property(kAudioHardwarePropertyDefaultInputDevice)
    private static let isRunning = AudioObject.Property(kAudioDevicePropertyDeviceIsRunningSomewhere)

    /// The first versions of macOS 14 may not know the processes. There the default microphone has to do.
    private static let knowsProcesses = AudioObject.system.has(processes)

    /// After a change of these it is time for an `update`.
    static var sources: [AudioObject.Property] { knowsProcesses ? [processes, devices] : [microphone] }

    private var listeners: [AudioObject: AudioObjectListener] = [:]
    private(set) var isAnyoneRecording = false

    mutating func update(listen: (AudioObject, AudioObject.Property) -> AudioObjectListener) {
        let recorders = Self.knowsProcesses ? Self.otherProcesses : Set(AudioObject.system.objects(Self.microphone))
        // CoreAudio keeps silent when `isRecording` changes, it only tells that an app began or ended to use sound.
        // An app that was playing already gives no sign at all, so the microphones are watched too.
        var signs = Dictionary(uniqueKeysWithValues: recorders.map { ($0, Self.knowsProcesses ? Self.isBusy : Self.isRunning) })
        if Self.knowsProcesses {
            for device in AudioObject.system.objects(Self.devices) where !device.objects(Self.inputs).isEmpty {
                signs[device] = Self.isRunning
            }
        }
        for (object, listener) in listeners where signs[object] == nil {
            listener.stop()
            listeners[object] = nil
        }
        for (object, sign) in signs where listeners[object] == nil { listeners[object] = listen(object, sign) }
        let answer = Self.knowsProcesses ? Self.isRecording : Self.isRunning
        isAnyoneRecording = recorders.contains { $0.value(answer, like: UInt32(0)) == 1 }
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
