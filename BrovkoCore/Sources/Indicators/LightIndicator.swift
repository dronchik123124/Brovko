/// Decides what a brightness key does. The level also moves with the light in the room,
/// so only changes that are known to come from a person are shown.
public struct LightIndicator: Equatable, Sendable {
    public struct Order: Equatable, Sendable {
        public var level: Double?
        public var hud: HUD
    }

    private var keeper = LevelKeeper()
    private var shown: Double?
    private var quiet = QuietTime()

    public init() {}

    /// - Parameter level: nothing when there is no built-in display to change, for example with the lid closed.
    public func claims(_ level: Double?) -> Set<MediaKey> {
        level != nil && keeper.isObeyed ? [.brightnessUp, .brightnessDown] : []
    }

    public mutating func press(_ press: MediaKeyPress, level: Double, at time: Double) -> Order? {
        guard press.isDown, press.key.kind == .brightness else { return nil }
        let step = keeper.press(up: press.key == .brightnessUp, isFine: press.isFine, reading: level, at: time)
        shown = step.level
        return Order(
            level: step.limit == nil ? step.level : nil,
            hud: HUD(kind: .brightness, level: step.level, limit: step.limit)
        )
    }

    public mutating func answered(_ level: Double?) { keeper.answered(level) }

    /// A person moved the brightness somewhere else: with a key that macOS handled or with a slider.
    public mutating func changedByPerson(to level: Double, at time: Double) -> HUD? {
        let level = keeper.level(for: level, at: time)
        defer { shown = level }
        guard !quiet.contains(time), level != shown else { return nil }
        return HUD(kind: .brightness, level: level)
    }

    public mutating func hush(from time: Double, for seconds: Double = QuietTime.afterStart) {
        quiet.extend(from: time, by: seconds)
    }

    /// The display went away or came back.
    public mutating func forget() {
        keeper.forget()
        shown = nil
    }
}
