import BrovkoCore
import Observation

/// Shows on the real notch what a setting does. The settings window knows nothing about the island itself.
@MainActor
@Observable
final class NotchDemo {
    @ObservationIgnored let play: @MainActor (MotionKind) -> Void
    @ObservationIgnored let show: @MainActor (HUD, Double) -> Void

    init(play: @escaping @MainActor (MotionKind) -> Void, show: @escaping @MainActor (HUD, Double) -> Void) {
        self.play = play
        self.show = show
    }
}
