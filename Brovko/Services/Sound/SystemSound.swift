import BrovkoCore
import CoreAudio
import Foundation

/// The sound of the Mac, whatever device plays it right now.
@MainActor
protocol SoundControl: AnyObject {
    /// Nothing when the level of the device cannot be changed.
    var state: SoundState? { get }
    var changed: (@MainActor () -> Void)? { get set }
    /// - Parameter done: gets the level the device reports afterwards, or nothing if it refused.
    func apply(level: Double?, isMuted: Bool?, done: @escaping @MainActor (Double?) -> Void)
}

/// Asks and tells CoreAudio on a queue of its own: one step takes as long as a whole frame of animation.
@MainActor
final class SystemSound: SoundControl {
    private(set) var state: SoundState?
    var changed: (@MainActor () -> Void)?

    private let hardware = Hardware()

    init() {
        hardware.start { [weak self] state in
            self?.state = state
            self?.changed?()
        }
    }

    func apply(level: Double?, isMuted: Bool?, done: @escaping @MainActor (Double?) -> Void) {
        hardware.apply(level: level, isMuted: isMuted) { [weak self] state, isObeyed in
            self?.state = state
            done(isObeyed ? state?.level : nil)
        }
    }

    /// Lives on its queue only.
    private final class Hardware: @unchecked Sendable {
        private let queue = DispatchQueue(label: "Brovko.sound", qos: .userInteractive)
        private var report: (@MainActor (SoundState?) -> Void)?
        private var device: OutputDevice?
        private var output = SoundOutput.speaker
        private var microphone: AudioObject?
        private var system: AudioObjectListener?
        private var listener: AudioObjectListener?
        private var microphoneListener: AudioObjectListener?

        private static let defaultMicrophone = AudioObject.Property(kAudioHardwarePropertyDefaultInputDevice)
        private static let isRunning = AudioObject.Property(kAudioDevicePropertyDeviceIsRunningSomewhere)

        func start(report: @escaping @MainActor (SoundState?) -> Void) {
            queue.async { [self] in
                self.report = report
                let properties = [
                    OutputDevice.defaultDevice, Self.defaultMicrophone, AudioObject.Property(kAudioHardwarePropertyServiceRestarted),
                ]
                system = AudioObjectListener(.system, properties) { [weak self] in
                    guard let self else { return }
                    queue.async { self.follow() }
                }
                follow()
            }
        }

        func apply(level: Double?, isMuted: Bool?, done: @escaping @MainActor (SoundState?, Bool) -> Void) {
            queue.async { [self] in
                var isObeyed = device != nil
                if let isMuted, device?.setMuted(isMuted) == false { isObeyed = false }
                if let isMuted, let alerts = OutputDevice(OutputDevice.alertDevice), alerts.object != device?.object {
                    _ = alerts.setMuted(isMuted)
                }
                if let level, device?.setVolume(level) == false { isObeyed = false }
                let state = state, result = isObeyed
                DispatchQueue.main.async { done(state, result) }
            }
        }

        /// Also runs after the audio service was restarted, when every old listener is gone.
        private func follow() {
            listener?.stop()
            device = OutputDevice()
            listener = device.map { device in
                AudioObjectListener(device.object, device.properties) { [weak self] in
                    guard let self else { return }
                    queue.async { self.notice() }
                }
            }
            microphoneListener?.stop()
            microphone = AudioObject.system.value(Self.defaultMicrophone, like: AudioObjectID(0)).map(AudioObject.init)
            microphoneListener = microphone.map { microphone in
                AudioObjectListener(microphone, [Self.isRunning]) { [weak self] in
                    guard let self else { return }
                    queue.async { self.notice() }
                }
            }
            notice()
        }

        private func notice() {
            output = device?.output ?? .speaker
            let state = state, report = report
            DispatchQueue.main.async { report?(state) }
        }

        private var state: SoundState? {
            guard let device, let level = device.volume else { return nil }
            return SoundState(
                device: device.object.id, output: output, level: level, isMuted: device.isMuted, canMute: device.canMute,
                isMicrophoneOn: microphone?.value(Self.isRunning, like: UInt32(0)) == 1
            )
        }
    }
}
