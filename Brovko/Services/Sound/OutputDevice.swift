import AudioToolbox
import BrovkoCore
import CoreAudio
import IOKit.audio

/// The device the sound goes to, with the two things the volume keys change.
struct OutputDevice {
    static let defaultDevice = AudioObject.Property(kAudioHardwarePropertyDefaultOutputDevice)

    /// The slider from the menu bar. It works for devices with one level and for those with a level per channel.
    private static let level = AudioObject.Property(
        kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope: kAudioObjectPropertyScopeOutput
    )
    private static let source = AudioObject.Property(kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput)

    let object: AudioObject
    private let mutes: [AudioObject.Property]

    init?() {
        guard let id = AudioObject.system.value(Self.defaultDevice, like: AudioObjectID(0)), id != kAudioObjectUnknown else { return nil }
        object = AudioObject(id: id)
        mutes = Self.mutes(of: object)
    }

    /// Everything that is worth listening to.
    var properties: [AudioObject.Property] { [Self.level, Self.source] + mutes }

    var canMute: Bool { !mutes.isEmpty }
    var isMuted: Bool { canMute && mutes.allSatisfy { object.value($0, like: UInt32(0)) == 1 } }

    /// Nothing for a device that has its own volume control, like most displays.
    var volume: Double? {
        guard object.canSet(Self.level), let level = object.value(Self.level, like: Float32(0)) else { return nil }
        return Double(level)
    }

    func setVolume(_ level: Double) -> Bool { object.set(Self.level, to: Float32(level)) }

    func setMuted(_ isMuted: Bool) -> Bool {
        mutes.allSatisfy { object.set($0, to: UInt32(isMuted ? 1 : 0)) }
    }

    private static func mutes(of object: AudioObject) -> [AudioObject.Property] {
        let main = AudioObject.Property(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput)
        if object.canSet(main) { return [main] }
        let stereo = AudioObject.Property(kAudioDevicePropertyPreferredChannelsForStereo, scope: kAudioObjectPropertyScopeOutput)
        let channels = object.value(stereo, like: SIMD2<UInt32>(1, 2)) ?? SIMD2(1, 2)
        return [channels.x, channels.y]
            .map { AudioObject.Property(kAudioDevicePropertyMute, scope: kAudioObjectPropertyScopeOutput, element: $0) }
            .filter(object.canSet)
    }

    var output: SoundOutput {
        switch object.value(AudioObject.Property(kAudioDevicePropertyTransportType), like: UInt32(0)) {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE:
            let model = object.string(AudioObject.Property(kAudioDevicePropertyModelUID)) ?? ""
            return SoundOutput(bluetoothModel: model)
                ?? SoundOutput(bluetoothName: object.string(AudioObject.Property(kAudioObjectPropertyName)) ?? "")
        default:
            return hasHeadphonesPluggedIn ? .headphones : .speaker
        }
    }

    /// Some devices switch between the speaker and the jack, others are a separate device for the headphones.
    private var hasHeadphonesPluggedIn: Bool {
        if object.value(Self.source, like: UInt32(0)) == UInt32(kIOAudioOutputPortSubTypeHeadphones) { return true }
        let streams = AudioObject.Property(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)
        guard let stream = object.value(streams, like: AudioObjectID(0)) else { return false }
        let terminal = AudioObject(id: stream).value(AudioObject.Property(kAudioStreamPropertyTerminalType), like: UInt32(0))
        return [kAudioStreamTerminalTypeHeadphones, UInt32(OUTPUT_HEADPHONES), UInt32(BIDIRECTIONAL_HEADSET)].contains(terminal)
    }
}
