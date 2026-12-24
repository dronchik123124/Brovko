import AVFAudio

/// The short sound macOS makes when the volume changes.
final class VolumeClick: @unchecked Sendable {
    /// Read from its place in the system, never copied into the app.
    private static let file = URL(fileURLWithPath: "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff")

    /// Starting a sound holds the caller for 10 ms and more, which is a whole frame of the island. Everything below lives on this queue.
    private let queue = DispatchQueue(label: "LiveNotch.click", qos: .userInteractive)
    private lazy var sound = try? Data(contentsOf: Self.file)
    private var player: AVAudioPlayer?

    /// - Parameter isInverted: Shift turns the choice from the system settings around for one press.
    func play(isInverted: Bool) {
        let isWanted = UserDefaults.standard.bool(forKey: "com.apple.sound.beep.feedback")
        guard isWanted != isInverted else { return }
        queue.async { [self] in
            guard let sound else { return }
            player?.stop()
            // A new player follows the device that is in use now
            player = try? AVAudioPlayer(data: sound)
            player?.play()
        }
    }
}
