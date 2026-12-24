/// One Claude Code session, as far as its events tell.
public struct AgentSession: Equatable, Identifiable, Sendable {
    public enum Activity: Equatable, Sendable {
        /// Open, but nobody has asked for anything yet.
        case ready
        case thinking
        case working(AgentWork)
        /// Waits for a permission or an answer.
        case asking
        case done
        /// Finished a while ago, and the person has not come back.
        case idle
        case failed
        /// The person pressed Esc.
        case stopped
        case asleep
        case leaving
    }

    struct Request: Equatable, Sendable {
        /// Nothing for the main agent.
        var agent: String?
        /// Nothing when only a notification told about it.
        var tool: String?
        var time: Double
    }

    struct Call: Equatable, Sendable {
        var id: String?
        var tool: String
        var time: Double
    }

    public let id: String
    public internal(set) var project: String
    public internal(set) var process: Int32?
    public internal(set) var terminal: String?
    public internal(set) var app: String?
    public internal(set) var failure: AgentFailure?
    public internal(set) var hasBackgroundTasks = false
    /// When `activity` became what it is.
    public internal(set) var since: Double
    public internal(set) var turnStarted: Double?
    /// The closed island has shown it long enough, and only the card still does.
    public internal(set) var isCardOnly = false
    /// The person has brought it back by hand, so it stays in the island as long as in the card.
    var isRecalled = false
    /// Silent for so long that the card does not show it either. The next event brings it back.
    public internal(set) var isForgotten = false

    /// What goes on under a pending request or a nap.
    var base = Activity.ready
    var requests: [Request] = []
    /// The tools that run, in the order of their start.
    var calls: [Call] = []
    /// Tools of this turn whose end came before the word of their start.
    var endedCalls: Set<String> = []
    /// The time of the event that began or ended the turn. Tools from before it do not count any more.
    var turnEdge = -Double.infinity
    /// The subagents and when each was last heard. Their stops get lost sometimes, so a count would drift.
    var helpers: [String: Double] = [:]
    /// The ones that ended lately and when, in the time of the events.
    var endedHelpers: [String: Double] = [:]
    var plan = AgentPlan()
    /// The time of the last whole list. A move from before it is already in it.
    var planListed = -Double.infinity
    /// A plan that this turn has not touched may be left from another one.
    var isPlanCurrent = false
    var isAsleep = false
    /// When the island began to show what is new. A result that nobody saw is told once more.
    var toldAt: Double
    /// When the last turn ended, until there is something newer to tell.
    var resultAt: Double?
    /// When the last event reached the app, and the newest time written in one.
    var heard: Double
    var newest: Double
    /// When a session that is over goes from the list.
    var endsAt: Double?

    init(_ message: AgentMessage, at time: Double) {
        id = message.session
        project = message.project
        since = time
        toldAt = time
        heard = time
        newest = message.time
    }

    public var activity: Activity { isAsleep ? .asleep : awake }

    /// The same without the nap.
    var awake: Activity {
        if base == .leaving { return .leaving }
        return requests.isEmpty ? base : .asking
    }

    public var isBusy: Bool {
        switch activity {
        case .thinking, .working, .asking: true
        default: false
        }
    }

    /// The tool that runs or waits for a permission.
    public var tool: String? {
        switch activity {
        case .asking: requests.last?.tool
        case .working: calls.last?.tool
        default: nil
        }
    }

    /// The step of the plan that goes on, while Claude works on it.
    public var step: (number: Int, total: Int)? {
        switch activity {
        case .thinking, .working: break
        default: return nil
        }
        guard isPlanCurrent, let current = plan.current else { return nil }
        return (current, plan.steps.count)
    }

    public var helperCount: Int { helpers.count }

    /// The moment to count the shown time from. A busy session counts the whole turn, not every tool anew.
    public var clockStart: Double { isBusy ? turnStarted ?? since : since }

    /// The most important one comes first.
    var rank: Int {
        switch activity {
        case .asking: 0
        case .failed: 1
        case .thinking, .working: 2
        case .done: 3
        case .leaving: 4
        case .ready, .stopped: 5
        case .idle: 6
        case .asleep: 7
        }
    }
}
