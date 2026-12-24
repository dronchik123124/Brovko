/// A short demonstration in the island. These sessions never join the list watched by the helper.
public enum AgentPreview: CaseIterable, Hashable, Sendable {
    public enum Display: Sendable { case compact, card }

    case pose(AgentPose)
    case question
    case helpers

    public static let allCases: [Self] = AgentPose.allCases.map(Self.pose) + [.question, .helpers]

    public var pose: AgentPose {
        switch self {
        case .pose(let pose): pose
        case .question: .ask
        case .helpers: .work
        }
    }

    public var duration: Double { pose == .leave ? AgentSession.farewell : 45 }

    public func sessions(at time: Double) -> [AgentSession] {
        var message = AgentMessage(.sessionStart, session: "preview", time: time)
        message.project = "Demo"
        var session = AgentSession(message, at: time)
        func play(_ event: HookEvent, tool: String? = nil) {
            message.event = event
            message.tool = tool
            session.follow(message, at: time)
        }
        switch pose {
        case .enter, .sit: break
        case .think: play(.userPromptSubmit)
        case .sniff: play(.preToolUse, tool: "Read")
        case .dig: play(.preToolUse, tool: "Edit")
        case .run: play(.preToolUse, tool: "Bash")
        case .look: play(.preToolUse, tool: "WebSearch")
        case .work: play(.preToolUse, tool: self == .helpers ? "Agent" : "TaskUpdate")
        case .ask where self == .question: play(.preToolUse, tool: AgentSession.question)
        case .ask: play(.permissionRequest, tool: "Bash")
        case .wait: play(.permissionRequest)
        case .done: play(.stop)
        case .ball: session.base = .idle
        case .fail: play(.stopFailure)
        case .halt: play(.interrupt)
        case .sleep: session.isAsleep = true
        case .leave: play(.sessionEnd)
        }
        guard self == .helpers else { return [session] }
        message.agentType = "Explore"
        for index in 1...3 {
            message.agent = "helper-\(index)"
            play(.subagentStart)
        }
        var rows = [session]
        for (name, tool, age) in [("Website", "Read", 18.0), ("Tests", "Bash", 62.0)] {
            var other = AgentMessage(.preToolUse, session: name, time: time - age)
            other.project = name
            other.tool = tool
            var row = AgentSession(other, at: other.time)
            row.follow(other, at: other.time)
            rows.append(row)
        }
        return rows
    }
}
