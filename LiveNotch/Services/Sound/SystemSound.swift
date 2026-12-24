import LiveNotchCore
import CoreAudio
import Foundation

/// The sound of the Mac, whatever device plays it right now.
@MainActor
protocol SoundControl: AnyObject {
    /// Nothing when the level of the device cannot be changed.
    var state: SoundState? { get }
    var changed: (@MainActor () -> Void)? { get set }
    func apply(_ order: SoundIndicator.Order, done: @escaping @MainActor (SoundAnswer) -> Void)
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

    func apply(_ order: SoundIndicator.Order, done: @escaping @MainActor (SoundAnswer) -> Void) {
        hardware.apply(order) { [weak self] state, answer in
            self?.state = state
            done(answer)
        }
    }

    /// Lives on its queue only.
    private final class Hardware: @unchecked Sendable {
        private let queue = DispatchQueue(label: "LiveNotch.sound", qos: .userInteractive)
        private var report: (@MainActor (SoundState?) -> Void)?
        private var device: OutputDevice?
        private var output = SoundOutput.speaker
        private var recorders = Recorders()
        private var restart: AudioObjectListener?
        private var system: AudioObjectListener?
        private var layout: AudioObjectListener?
        private var values: AudioObjectListener?
        private var processes: AudioObjectListener?

        func start(report: @escaping @MainActor (SoundState?) -> Void) {
            queue.async { [self] in
                self.report = report
                build()
            }
        }

        func apply(_ order: SoundIndicator.Order, done: @escaping @MainActor (SoundState?, SoundAnswer) -> Void) {
            queue.async { [self] in
                let isInTime = device?.object.id == order.device
                let isObeyed = isInTime && carryOut(order), state = state
                let answer: SoundAnswer = switch state {
                case _ where !isInTime: .late
                case let state? where isObeyed: .done(state)
                default: .refused(state)
                }
                DispatchQueue.main.async { done(state, answer) }
            }
        }

        private func carryOut(_ order: SoundIndicator.Order) -> Bool {
            var isObeyed = true
            if let isMuted = order.isMuted {
                if device?.setMuted(isMuted) == false { isObeyed = false }
                if let alerts = OutputDevice(OutputDevice.alertDevice), alerts.object != device?.object { _ = alerts.setMuted(isMuted) }
            }
            if let level = order.level, device?.setVolume(level) == false { isObeyed = false }
            return isObeyed
        }

        private func listen(
            _ object: AudioObject, _ properties: [AudioObject.Property], then act: @escaping @Sendable (Hardware) -> Void
        ) -> AudioObjectListener {
            AudioObjectListener(object, properties) { [weak self] in
                guard let self else { return }
                queue.async { act(self) }
            }
        }

        /// Also runs after the audio service was restarted, when every old listener is gone.
        private func build() {
            for listener in [restart, system, processes] { listener?.stop() }
            recorders.stop()
            restart = listen(.system, [AudioObject.Property(kAudioHardwarePropertyServiceRestarted)]) { $0.build() }
            system = listen(.system, [OutputDevice.defaultDevice]) { $0.follow() }
            processes = listen(.system, Recorders.sources) { $0.followRecorders() }
            followRecorders()
            follow()
        }

        /// Also runs when a device gets other controls than it had, for example a headset at the start of a call.
        private func follow() {
            layout?.stop()
            values?.stop()
            device = OutputDevice()
            layout = device.map { listen($0.object, OutputDevice.layout) { $0.follow() } }
            values = device.map { listen($0.object, $0.values) { $0.notice() } }
            notice()
        }

        private func followRecorders() {
            recorders.update { object, sign in listen(object, [sign]) { $0.followRecorders() } }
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
