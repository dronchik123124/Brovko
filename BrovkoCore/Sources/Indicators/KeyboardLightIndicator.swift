/// Decides which changes of the light under the keys are worth showing. macOS never says who made them,
/// so with automatic brightness on they stay unseen: that one moves the light all day long.
public struct KeyboardLightIndicator: Equatable, Sendable {
    /// The way a person can go with one press. macOS jumps to zero from anywhere.
    static let step = 1 / 16.0

    private var known: Double?
    private var quiet = QuietTime()

    public init() {}

    /// - Parameter isDimmed: the light went out only because nobody types.
    /// - Parameter isSuppressed: something keeps the light off, for example the closed lid or a level of zero.
    public mutating func changed(to level: Double, isAutomatic: Bool, isDimmed: Bool, isSuppressed: Bool, at time: Double) -> HUD? {
        guard !isDimmed else { return nil }
        if isSuppressed, level == 0, let known, known > Self.step * 1.5 { return nil }
        defer { known = level }
        guard let known, abs(level - known) >= 0.002, !isAutomatic, !quiet.contains(time) else { return nil }
        return HUD(kind: .keyboardLight, level: level)
    }

    public mutating func hush(from time: Double, for seconds: Double = QuietTime.afterStart) {
        quiet.extend(from: time, by: seconds)
    }
}
