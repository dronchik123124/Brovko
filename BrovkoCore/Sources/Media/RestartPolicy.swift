/// How to bring back a helper that keeps ending: wait longer every time, and stop when there is no point.
public struct RestartPolicy: Equatable, Sendable {
    public enum Decision: Equatable, Sendable {
        case restart(after: Double)
        case giveUp
    }

    static let firstPause = 1.0
    static let attempts = 5
    /// A helper that lived this long was fine, and whatever ended it is a new story.
    static let healthyLife = 60.0

    private var failures = 0

    public init() {}

    /// - Parameter lifetime: how many seconds the helper worked before it ended.
    public mutating func ended(after lifetime: Double) -> Decision {
        if lifetime >= Self.healthyLife { failures = 0 }
        guard failures < Self.attempts else { return .giveUp }
        defer { failures += 1 }
        var pause = Self.firstPause
        for _ in 0..<failures { pause *= 2 }
        return .restart(after: pause)
    }
}
