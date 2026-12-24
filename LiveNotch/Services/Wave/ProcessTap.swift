import LiveNotchCore
import CoreAudio
import Foundation

/// Listens to what some processes play and turns it into the heights of the bars. The sound itself goes nowhere.
///
/// Works on a queue of its own, because the first start waits there while macOS asks for the permission.
@available(macOS 14.4, *)
actor ProcessTap {
    enum Failure: Error, Equatable {
        case tap(OSStatus)
        case device(OSStatus)
        case format
        case start(OSStatus)
    }

    private let queue = DispatchSerialQueue(label: "LiveNotch.tap", qos: .userInitiated)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var name = ""
    private var proc: AudioDeviceIOProcID?

    /// Takes the place of the previous one, if there is one.
    func start(_ processes: [AudioObjectID], mailbox: WaveMailbox) throws(Failure) {
        stop()
        do {
            try open(processes, mailbox: mailbox)
        } catch {
            stop()
            throw error
        }
    }

    func stop() {
        if let proc {
            AudioDeviceStop(device, proc)
            AudioDeviceDestroyIOProcID(device, proc)
        }
        proc = nil
        // After a restart of the sound service the same number may belong to a device that the person has made
        let uid = AudioObject.Property(kAudioDevicePropertyDeviceUID)
        if device != kAudioObjectUnknown, AudioObject(id: device).string(uid) == name { AudioHardwareDestroyAggregateDevice(device) }
        device = kAudioObjectUnknown
        if tap != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tap) }
        tap = kAudioObjectUnknown
    }

    private func open(_ processes: [AudioObjectID], mailbox: WaveMailbox) throws(Failure) {
        let description = CATapDescription(monoMixdownOfProcesses: processes)
        description.name = "Live Notch wave"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        var status = AudioHardwareCreateProcessTap(description, &tap)
        guard status == noErr, tap != kAudioObjectUnknown else { throw .tap(status) }

        // Only the tap is inside and no output: AirPods in a running device like this one are said to stop moving
        // to the phone. There is no auto start key either, with it the question about the permission never comes.
        name = "\(OutputList.ownPrefix).wave.\(UUID().uuidString)"
        let layout: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Live Notch wave",
            kAudioAggregateDeviceUIDKey: name,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]
            ],
        ]
        status = AudioHardwareCreateAggregateDevice(layout as CFDictionary, &device)
        guard status == noErr, device != kAudioObjectUnknown else { throw .device(status) }

        let input = AudioObject.Property(kAudioDevicePropertyStreamFormat, scope: kAudioObjectPropertyScopeInput)
        let format = AudioObject(id: device).value(input, like: AudioStreamBasicDescription())
            ?? AudioObject(id: tap).value(AudioObject.Property(kAudioTapPropertyFormat), like: AudioStreamBasicDescription())
        guard
            let format, format.mFormatID == kAudioFormatLinearPCM, format.mBitsPerChannel == 32,
            format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
            let block = Self.block(sampleRate: format.mSampleRate, mailbox: mailbox)
        else { throw .format }

        let audio = DispatchQueue(label: "LiveNotch.wave", qos: .userInteractive)
        status = AudioDeviceCreateIOProcIDWithBlock(&proc, device, audio, block)
        guard status == noErr, let proc else { throw .start(status) }
        status = AudioDeviceStart(device, proc)
        guard status == noErr else { throw .start(status) }
    }

    /// Static, because a closure that touches `self` belongs to the actor,
    /// and Swift stops the app when such a closure runs on the audio queue.
    private static func block(sampleRate: Double, mailbox: WaveMailbox) -> AudioDeviceIOBlock? {
        guard let analyzer = WaveAnalyzer(sampleRate: sampleRate) else { return nil }
        return { _, input, _, _, _ in
            let buffer = input.pointee.mBuffers
            let channels = Int(buffer.mNumberChannels)
            guard let data = buffer.mData, channels > 0 else { return }
            let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.stride / channels
            let samples = data.assumingMemoryBound(to: Float.self)
            if let snapshot = analyzer.feed(samples, count: count, stride: channels) { mailbox.post(snapshot) }
        }
    }
}
