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
        private var recorders = Recorders()
        private var system: AudioObjectListener?
        private var layout: AudioObjectListener?
        private var values: AudioObjectListener?
        private var processes: AudioObjectListener?

        func start(report: @escaping @MainActor (SoundState?) -> Void) {
            queue.async { [self] in
                self.report = report
                let properties = [OutputDevice.defaultDevice, AudioObject.Property(kAudioHardwarePropertyServiceRestarted)]
                system = listen(.system, properties) { $0.follow() }
                processes = listen(.system, [Recorders.processes]) { $0.followRecorders() }
                followRecorders()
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

        private func listen(
            _ object: AudioObject, _ properties: [AudioObject.Property], then act: @escaping @Sendable (Hardware) -> Void
        ) -> AudioObjectListener {
            AudioObjectListener(object, properties) { [weak self] in
                guard let self else { return }
                queue.async { act(self) }
            }
        }

        /// Also runs after the audio service was restarted, when every old listener is gone,
        /// and when a device gets other controls than it had, for example a headset at the start of a call.
        private func follow() {
            layout?.stop()
            values?.stop()
            device = OutputDevice()
            layout = device.map { listen($0.object, OutputDevice.layout) { $0.follow() } }
            values = device.map { listen($0.object, $0.values) { $0.notice() } }
            notice()
        }

        private func followRecorders() {
            recorders.update { process in listen(process, [Recorders.isRecording]) { $0.followRecorders() } }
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
                isMicrophoneOn: recorders.isAnyoneRecording
            )
        }
    }
}
