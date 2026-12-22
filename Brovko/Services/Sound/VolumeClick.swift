import AVFAudio

/// The short sound macOS makes when the volume changes.
@MainActor
final class VolumeClick {
    /// Read from its place in the system, never copied into the app.
    private static let file = URL(fileURLWithPath: "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff")

    private lazy var sound = try? Data(contentsOf: Self.file)
    private var player: AVAudioPlayer?

    /// - Parameter isInverted: Shift turns the choice from the system settings around for one press.
    func play(isInverted: Bool) {
        let isWanted = UserDefaults.standard.bool(forKey: "com.apple.sound.beep.feedback")
        guard isWanted != isInverted, let sound else { return }
        player?.stop()
        // A new player follows the device that is in use now
        player = try? AVAudioPlayer(data: sound)
        player?.play()
    }
}
