import CoreAudio

/// The apps that take sound in right now. A device alone cannot tell: a headset is one device
/// for both directions, and a call may use another microphone than the default one.
struct Recorders {
    static let processes = AudioObject.Property(kAudioHardwarePropertyProcessObjectList)
    static let isRecording = AudioObject.Property(kAudioProcessPropertyIsRunningInput)

    private var listeners: [AudioObject: AudioObjectListener] = [:]
    private(set) var isAnyoneRecording = false

    mutating func update(listen: (AudioObject) -> AudioObjectListener) {
        let processes = Set(AudioObject.system.objects(Self.processes))
        for (process, listener) in listeners where !processes.contains(process) {
            listener.stop()
            listeners[process] = nil
        }
        for process in processes where listeners[process] == nil { listeners[process] = listen(process) }
        isAnyoneRecording = processes.contains { $0.value(Self.isRecording, like: UInt32(0)) == 1 }
    }
}
