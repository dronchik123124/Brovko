/// Slows down what a busy session looks like. Most tools take a few milliseconds, and a character
/// that followed each of them would twitch between two pictures instead of playing either.
public struct AgentPace: Sendable {
    /// How long one kind of work stays in the picture at least.
    static let hold = 1.0

    private struct Shown {
        var session: AgentSession
        var time: Double
    }

    private var shown: [String: Shown] = [:]
    /// When to call `follow` again even if nothing happens.
    public private(set) var nextCheck: Double?

    public init() {}

    /// Only thinking and working wait for their turn. A request, a result or a failure is shown at once.
    public mutating func follow(_ sessions: [AgentSession], at time: Double) -> [AgentSession] {
        var next: [String: Shown] = [:]
        nextCheck = nil
        let rows = sessions.map { session in
            var row = session
            var start = time
            if let last = shown[session.id], last.session.isAtWork, session.isAtWork {
                if last.session.activity == session.activity {
                    // The same film goes on, a new beginning would be a jerk too
                    row.since = last.session.since
                    start = last.time
                } else if time < last.time + Self.hold {
                    row.base = last.session.base
                    row.calls = last.session.calls
                    row.since = last.session.since
                    start = last.time
                    nextCheck = min(nextCheck ?? .infinity, last.time + Self.hold)
                } else {
                    row.since = time
                }
            }
            next[session.id] = Shown(session: row, time: start)
            return row
        }
        shown = next
        return rows
    }
}

extension AgentSession {
    fileprivate var isAtWork: Bool {
        switch activity {
        case .thinking, .working: true
        default: false
        }
    }
}
