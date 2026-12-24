import LiveNotchCore
import CoreAudio
import Foundation

/// Headphones and Bluetooth speakers from the list of sound devices.
@MainActor
final class SoundDevices {
    var changed: () -> Void = {}

    private static let list = AudioObject.Property(kAudioHardwarePropertyDevices)
    private var listener: SoundSystemListener?

    static var all: [DeviceSighting] { AudioObject.system.objects(list).compactMap(sighting) }

    func start() {
        guard listener == nil else { return }
        listener = SoundSystemListener([Self.list]) { [weak self] _ in self?.changed() }
    }

    func stop() {
        listener?.stop()
        listener = nil
    }

    private static func sighting(_ object: AudioObject) -> DeviceSighting? {
        let streams = AudioObject.Property(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)
        guard
            !object.objects(streams).isEmpty,
            let name = object.string(AudioObject.Property(kAudioObjectPropertyName)), !name.isEmpty
        else { return nil }
        let output = OutputDevice(object).output
        switch object.value(AudioObject.Property(kAudioDevicePropertyTransportType), like: UInt32(0)) {
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: break
        case kAudioDeviceTransportTypeBuiltIn where output == .headphones: break
        default: return nil
        }
        return DeviceSighting(
            address: object.string(AudioObject.Property(kAudioDevicePropertyDeviceUID)), name: name, kind: Device.Kind(output)
        )
    }
}
