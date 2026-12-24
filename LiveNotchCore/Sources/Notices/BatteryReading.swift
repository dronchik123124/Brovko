import Foundation

/// What macOS says about the battery of this Mac at one moment.
public struct BatteryReading: Equatable, Sendable {
    /// From 0 to 100.
    public var level: Int
    public var isPluggedIn: Bool
    public var isCharging: Bool
    /// The word of macOS, which may come before the last percent.
    public var isCharged: Bool
    public var isLowPower: Bool
    /// Until it is full or empty. After every change macOS needs about a minute to know this.
    public var minutes: Int?

    public init(
        level: Int, isPluggedIn: Bool = false, isCharging: Bool = false, isCharged: Bool = false, isLowPower: Bool = false,
        minutes: Int? = nil
    ) {
        self.level = level.clamped(to: 0...100)
        self.isPluggedIn = isPluggedIn
        self.isCharging = isCharging
        self.isCharged = isCharged
        self.isLowPower = isLowPower
        self.minutes = minutes
    }

    /// - Parameter source: the description of a power source from IOKit. Anything but a battery inside this Mac gives nothing.
    public init?(powerSource source: [String: Any], isLowPower: Bool) {
        guard
            source["Type"] as? String == "InternalBattery", source["Is Present"] as? Bool != false,
            let level = Self.percent(of: source)
        else { return nil }
        let isPluggedIn = source["Power Source State"] as? String == "AC Power"
        let isCharging = isPluggedIn && source["Is Charging"] as? Bool == true
        let minutes = (isPluggedIn ? isCharging ? source["Time to Full Charge"] : nil : source["Time to Empty"]) as? Int
        self.init(
            level: level, isPluggedIn: isPluggedIn, isCharging: isCharging, isCharged: source["Is Charged"] as? Bool == true,
            isLowPower: isLowPower, minutes: minutes.flatMap { $0 > 0 ? $0 : nil }
        )
    }

    static func percent(of source: [String: Any]) -> Int? {
        guard let current = source["Current Capacity"] as? Int else { return nil }
        let most = source["Max Capacity"] as? Int ?? 100
        return most > 0 ? Int((Double(current) / Double(most) * 100).rounded()).clamped(to: 0...100) : nil
    }

    public var isFull: Bool { isPluggedIn && (isCharged || level == 100) }
}
