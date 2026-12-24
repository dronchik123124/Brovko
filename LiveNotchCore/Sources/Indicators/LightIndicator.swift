/// Decides what a brightness key does. The level also moves with the light in the room,
/// so only changes that are known to come from a person are shown.
public struct LightIndicator: Equatable, Sendable {
    public struct Order: Equatable, Sendable {
        public var level: Double?
        public var hud: HUD
    }

    /// For so long the same level again is only an echo. Later it is news: the light in the room
    /// changes the level without a word, and a person brings it back.
    static let echo = 0.5

    private var keeper = LevelKeeper()
    private var shown: Double?
    private var shownAt = 0.0
    private var quiet = QuietTime()

    public init() {}

    /// - Parameter level: nothing when there is no built-in display to change, for example with the lid closed.
    public func claims(_ level: Double?) -> Set<MediaKey> {
        level != nil && keeper.isObeyed ? [.brightnessUp, .brightnessDown] : []
    }

    public mutating func press(_ press: MediaKeyPress, level: Double, at time: Double) -> Order? {
        guard press.isDown, press.key.kind == .brightness else { return nil }
        let step = keeper.press(up: press.key == .brightnessUp, isFine: press.isFine, reading: level, at: time)
        show(step.level, at: time)
        return Order(
            level: step.limit == nil ? step.level : nil,
            hud: HUD(kind: .brightness, level: step.level, limit: step.limit)
        )
    }

    public mutating func answered(_ level: Double?) {
        keeper.answered(level)
        if !keeper.isObeyed { shown = nil }
    }

    /// A person moved the brightness somewhere else: with a key that macOS handled or with a slider.
    public mutating func changedByPerson(to level: Double, at time: Double) -> HUD? {
        keeper.noticed(level, at: time)
        let level = keeper.level(for: level, at: time)
        guard level != shown || time - shownAt >= Self.echo else { return nil }
        show(level, at: time)
        return quiet.contains(time) ? nil : HUD(kind: .brightness, level: level)
    }

    private mutating func show(_ level: Double, at time: Double) {
        shown = level
        shownAt = time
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
