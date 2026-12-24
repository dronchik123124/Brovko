/// What is known about new versions and when to ask for them again. Times are seconds since 1970.
public struct UpdateMemory: Codable, Equatable, Sendable {
    static let interval = 86400.0
    /// After a question without an answer, for example without a network.
    static let retry = 3600.0
    /// Right after a launch there is more important work.
    static let warmup = 20.0

    public private(set) var checkedAt: Double?
    public private(set) var newest: Release?
    private var failedAt: Double?

    public init() {}

    /// - Returns: whether GitHub gave a clear answer.
    @discardableResult
    public mutating func receive(_ answer: ReleaseAnswer, at time: Double) -> Bool {
        switch answer {
        case .newest(let release): newest = release
        case .nothingPublished: newest = nil
        case .unclear:
            failedAt = time
            return false
        }
        checkedAt = time
        failedAt = nil
        return true
    }

    /// The release worth telling about, if there is one.
    public func update(from current: AppVersion) -> Release? {
        newest.flatMap { $0.version > current ? $0 : nil }
    }

    /// How long to wait with the next question that nobody pressed a button for.
    public func wait(at time: Double) -> Double {
        let next = max(checkedAt.map { $0 + Self.interval } ?? time, failedAt.map { $0 + Self.retry } ?? time)
        // A clock that has been set back must not put the question off for years
        return min(max(next - time, Self.warmup), Self.interval)
    }
}
