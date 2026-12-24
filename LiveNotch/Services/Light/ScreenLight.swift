import AppKit
import LiveNotchCore

/// The brightness of the built-in display. Every other display belongs to macOS.
@MainActor
protocol LightControl: AnyObject {
    /// Nothing when there is no such display right now, for example with the lid closed.
    var level: Double? { get }
    /// Only for changes made by a person.
    var changedByPerson: (@MainActor (Double) -> Void)? { get set }
    /// Returns the level the display reports afterwards, or nothing if it refused.
    func move(to level: Double) -> Double?
    /// Looks for the display again.
    func refresh()
}

@MainActor
final class ScreenLight: LightControl {
    var changedByPerson: (@MainActor (Double) -> Void)?

    private let brightness = DisplayBrightness()
    private var display: CGDirectDisplayID?
    private var events: BrightnessEvents?

    init() { refresh() }

    var level: Double? { display.flatMap { brightness?.level(of: $0) } }

    func move(to level: Double) -> Double? {
        guard let display, let now = self.level, brightness?.move(display, by: level - now) == true else { return nil }
        return self.level
    }

    func refresh() {
        let found = Self.builtInDisplay
        guard found != display else { return }
        events?.stop()
        display = found
        events = found.flatMap { display in
            BrightnessEvents(display: display) { [weak self] level in self?.changedByPerson?(level) }
        }
    }

    /// Asks only about displays that are there: macOS calls an unknown one built-in.
    private static var builtInDisplay: CGDirectDisplayID? {
        var displays = [CGDirectDisplayID](repeating: 0, count: 16)
        var count: UInt32 = 0
        guard CGGetActiveDisplayList(UInt32(displays.count), &displays, &count) == .success else { return nil }
        return displays.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsAsleep($0) == 0 }
    }
}
