/// A made-up session for the explanations. It goes through the same code as a real one.
public enum DemoSession: Sendable {
    case works
    case helpers
    case plan
    case asks
    case done
    case fails
    case waits
    case sleeps
    /// The island lets it go, the card still has it.
    case hides
    case ends

    public func sessions(at time: Double) -> [AgentSession] {
        var message = AgentMessage(.sessionStart, session: "demo", time: time - 1)
        message.project = "Website"
        var session = AgentSession(message, at: time)
        func hear(_ event: HookEvent, tool: String? = nil, plan: AgentPlan.Change? = nil) {
            message.event = event
            // Things that happen at the same moment count as one that came late
            message.time += 0.01
            message.tool = tool
            message.plan = plan
            session.follow(message, at: time)
        }
        hear(.userPromptSubmit)
        switch self {
        case .works: hear(.preToolUse, tool: "Edit")
        case .helpers:
            hear(.preToolUse, tool: "Agent")
            message.agentType = "Explore"
            for index in 1...3 {
                message.agent = "helper-\(index)"
                hear(.subagentStart)
            }
        case .plan:
            hear(.postToolUse, tool: "TodoWrite", plan: .list([.completed, .current, .pending].map { AgentPlan.Step(state: $0) }))
            hear(.preToolUse, tool: "Edit")
        case .asks: hear(.permissionRequest, tool: "Bash")
        case .done, .hides, .ends: hear(.stop)
        case .fails: hear(.stopFailure)
        case .waits: session.base = .idle
        case .sleeps:
            session.base = .idle
            session.isAsleep = true
        }
        return [session]
    }

    /// The same things a real session tells the island.
    var events: [IslandEvent] {
        let peek = IslandEvent.overlay(.peek(.agentSessions), seconds: 2.6)
        let isThere = [IslandEvent.contentChanged(.agentSessions, isThere: true), .activityStarted(.agentSessions)]
        switch self {
        case .works, .helpers, .plan, .waits, .sleeps: return isThere + [.attentionResolved]
        case .asks: return isThere + [.attentionRequested, peek]
        case .done, .fails: return isThere + [.attentionResolved, .activityChanged(.agentSessions), peek]
        case .hides: return [.contentChanged(.agentSessions, isThere: true), .attentionResolved, .activityEnded(.agentSessions)]
        case .ends: return [.attentionResolved, .activityEnded(.agentSessions), .contentChanged(.agentSessions, isThere: false)]
        }
    }
}
