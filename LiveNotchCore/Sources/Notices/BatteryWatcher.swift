/// Something about the battery that is worth a short notice.
public enum BatteryNews: String, CaseIterable, Sendable {
    case pluggedIn
    case unplugged
    case low
    case charged
    case lowPowerOn
    case lowPowerOff
}

/// Turns the readings of the battery into news. macOS sends a reading every minute or so, and nearly all of them are not news.
public struct BatteryWatcher: Sendable {
    /// The last warning, whatever level the person has chosen for the first one.
    static let critical = 5
    /// The level goes up and down by itself a little, and that must not bring the same warning again.
    static let slack = 3
    /// What happens right after the cable belongs to it: macOS may turn Low Power Mode on or off, or find the battery full.
    static let echo = 5.0

    private var last: BatteryReading?
    /// The level of the last warning since the battery was charged.
    private var warned: Int?
    private var hasToldFull = false
    private var cableMoved: Double?

    public init() {}

    public mutating func receive(_ reading: BatteryReading, at time: Double, settings: BatterySettings) -> BatteryNews? {
        let before = last
        last = reading
        if reading.isPluggedIn || reading.level > Int(settings.lowLevel) + Self.slack { warned = nil }
        let warning = Self.warning(at: reading, settings: settings)
        let isLow = warning.map { $0 < warned ?? .max } == true
        if isLow { warned = warning }
        let isFull = reading.isFull && !hasToldFull
        hasToldFull = reading.isPluggedIn && (hasToldFull || reading.isFull)
        // What was so before Live Notch has started is not news
        guard let before else { return nil }

        var news: [BatteryNews] = []
        if reading.isPluggedIn != before.isPluggedIn {
            cableMoved = time
            news.append(reading.isPluggedIn ? .pluggedIn : .unplugged)
        }
        let isEcho = cableMoved.map { time - $0 < Self.echo } == true && settings.tellsPower
        if isLow { news.append(.low) }
        if isFull, !isEcho { news.append(.charged) }
        if reading.isLowPower != before.isLowPower, !isEcho { news.append(reading.isLowPower ? .lowPowerOn : .lowPowerOff) }
        return settings.isOn ? news.first(where: settings.tells) : nil
    }

    private static func warning(at reading: BatteryReading, settings: BatterySettings) -> Int? {
        guard !reading.isPluggedIn else { return nil }
        return [critical, Int(settings.lowLevel)].first { reading.level <= $0 }
    }
}
