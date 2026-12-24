import AppKit
import LiveNotchCore

@MainActor
final class Haptics {
    /// Ticks closer than this feel like a broken trackpad.
    private static let pause = 0.3
    private var last = -Double.infinity

    func play(_ haptic: IslandEffect.Haptic) {
        let now = ProcessInfo.processInfo.systemUptime
        guard haptic == .trigger || now - last >= Self.pause else { return }
        last = now
        NSHapticFeedbackManager.defaultPerformer.perform(haptic == .trigger ? .alignment : .generic, performanceTime: .now)
    }
}
