/// Which news about the battery the island tells.
public struct BatterySettings: Codable, Equatable, Sendable {
    public static let durationRange: ClosedRange<Double> = 1...10
    public static let lowRange: ClosedRange<Double> = 10...50

    public var isOn = true
    public var duration = 3.0
    public var tellsPower = true
    public var tellsCharged = true
    public var tellsLowPower = true
    public var tellsLow = true
    /// macOS warns at 10, so this comes well before.
    public var lowLevel = 20.0
    public var soundsLow = false

    public init() {}

    public func tells(_ news: BatteryNews) -> Bool {
        switch news {
        case .pluggedIn, .unplugged: tellsPower
        case .low: tellsLow
        case .charged: tellsCharged
        case .lowPowerOn, .lowPowerOff: tellsLowPower
        }
    }

    mutating func clamp() {
        duration = duration.clamped(to: Self.durationRange)
        lowLevel = lowLevel.clamped(to: Self.lowRange)
    }
}

public enum DeviceStyle: String, CaseIterable, Codable, Sendable {
    /// A small model that turns to face the person.
    case model
    case symbol
}

/// The same for headphones, keyboards, mice and trackpads.
public struct DeviceSettings: Codable, Equatable, Sendable {
    public static let durationRange = BatterySettings.durationRange
    public static let lowRange: ClosedRange<Double> = 5...50

    public var isOn = true
    public var style = DeviceStyle.model
    public var duration = 3.0
    public var tellsConnected = true
    public var tellsDisconnected = true
    public var tellsLow = true
    public var lowLevel = 20.0
    public var soundsLow = false

    public init() {}

    mutating func clamp() {
        duration = duration.clamped(to: Self.durationRange)
        lowLevel = lowLevel.clamped(to: Self.lowRange)
    }
}

/// What the island tells about a Focus and what it keeps to itself during one.
public struct FocusSettings: Codable, Equatable, Sendable {
    public static let durationRange = BatterySettings.durationRange

    public var isOn = true
    public var duration = 3.0
    public var tellsOn = true
    public var tellsOff = true
    public var showsName = true
    public var soundsSleep = false
    public var replacesWave = false
    public var allowsBattery = true
    public var allowsDevices = true
    public var allowsAgents = true
    public var allowsCalendar = true

    public init() {}

    public func tells(_ news: FocusNews) -> Bool { isOn && (news.isOn ? tellsOn : tellsOff) }

    public func sounds(_ news: FocusNews) -> Bool { isOn && soundsSleep && news.isOn && news.mode.kind == .sleep }

    /// Whether a piece of news may appear while this Focus is on.
    public func allows(_ news: KeyPath<FocusSettings, Bool>, during mode: FocusMode?) -> Bool {
        !isOn || mode == nil || self[keyPath: news]
    }

    mutating func clamp() { duration = duration.clamped(to: Self.durationRange) }
}
