import AppKit
import LiveNotchCore
import CoreAudio
import Observation

/// The devices the sound can go to, the way Sound settings list them.
@MainActor
@Observable
final class OutputList {
    struct Device: Equatable {
        let object: AudioObject
        let name: String
        let symbol: String
    }

    private(set) var current: Device?

    @ObservationIgnored private var listener: SoundSystemListener?

    /// The start of the names of our own devices. They are private, but this app sees them.
    nonisolated static let ownPrefix = "io.github.dronchik123124.Brovko"

    private static let list = AudioObject.Property(kAudioHardwarePropertyDevices)
    private static let settings = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension?output")

    init() {
        listener = SoundSystemListener([OutputDevice.defaultDevice, Self.list]) { [weak self] _ in self?.update() }
        update()
    }

    private func update() {
        let device = OutputDevice().flatMap { Self.device($0.object) }
        if device != current { current = device }
    }

    /// Asked anew every time the menu opens.
    var all: [Device] { AudioObject.system.objects(Self.list).compactMap(Self.device) }

    /// The alerts go along when they used the same device before, as in macOS.
    func choose(_ device: Device) {
        let system = AudioObject.system
        let hadAlerts = system.value(OutputDevice.defaultDevice, like: AudioObjectID(0)) == system.value(OutputDevice.alertDevice, like: AudioObjectID(0))
        guard system.set(OutputDevice.defaultDevice, to: device.object.id) else {
            return Log.media.notice("The sound could not be moved to another device")
        }
        if hadAlerts, Self.has(kAudioDevicePropertyDeviceCanBeDefaultSystemDevice, device.object) {
            _ = system.set(OutputDevice.alertDevice, to: device.object.id)
        }
    }

    /// Speakers of the network appear in the list only after somebody has chosen them there.
    func openSettings() {
        if let settings = Self.settings { NSWorkspace.shared.open(settings) }
    }

    private static func device(_ object: AudioObject) -> Device? {
        guard
            !object.objects(AudioObject.Property(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)).isEmpty,
            has(kAudioDevicePropertyDeviceCanBeDefaultDevice, object),
            object.value(AudioObject.Property(kAudioDevicePropertyIsHidden), like: UInt32(0)) != 1,
            object.string(AudioObject.Property(kAudioDevicePropertyDeviceUID))?.hasPrefix(ownPrefix) == false,
            let name = object.string(AudioObject.Property(kAudioObjectPropertyName)), !name.isEmpty
        else { return nil }
        return Device(object: object, name: name, symbol: symbol(of: object))
    }

    private static func has(_ selector: AudioObjectPropertySelector, _ object: AudioObject) -> Bool {
        object.value(AudioObject.Property(selector, scope: kAudioObjectPropertyScopeOutput), like: UInt32(0)) == 1
    }

    private static func symbol(of object: AudioObject) -> String {
        let output = OutputDevice(object).output
        guard output == .speaker else { return output.symbol }
        return switch object.value(AudioObject.Property(kAudioDevicePropertyTransportType), like: UInt32(0)) {
        case kAudioDeviceTransportTypeBuiltIn: "laptopcomputer"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: "display"
        case kAudioDeviceTransportTypeAirPlay: "airplayaudio"
        default: "hifispeaker.fill"
        }
    }
}
