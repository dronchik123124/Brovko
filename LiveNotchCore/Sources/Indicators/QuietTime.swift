/// A stretch of time when things change by themselves and nobody wants to hear about it.
public struct QuietTime: Equatable, Sendable {
    public static let afterStart = 3.0
    public static let afterSwitch = 1.0

    private var end = -Double.infinity

    public init() {}

    public mutating func extend(from time: Double, by seconds: Double) { end = max(end, time + seconds) }
    public func contains(_ time: Double) -> Bool { time < end }
}
