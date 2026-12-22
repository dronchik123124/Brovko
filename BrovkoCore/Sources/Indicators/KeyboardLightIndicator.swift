/// Decides which changes of the light under the keys are worth showing. macOS never says who made them,
/// so with automatic brightness on they stay unseen: that one moves the light all day long.
public struct KeyboardLightIndicator: Equatable, Sendable {
    private var known: Double?
    private var quiet = QuietTime()

    public init() {}

    /// - Parameter isDimmed: the light went out only because nobody types.
    public mutating func changed(to level: Double, isAutomatic: Bool, isDimmed: Bool, at time: Double) -> HUD? {
        guard !isDimmed else { return nil }
        defer { known = level }
        guard let known, abs(level - known) >= 0.002, !isAutomatic, !quiet.contains(time) else { return nil }
        return HUD(kind: .keyboardLight, level: level)
    }

    public mutating func hush(from time: Double, for seconds: Double = QuietTime.afterStart) {
        quiet.extend(from: time, by: seconds)
    }
}
