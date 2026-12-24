extension AgentSession {
    /// A tool of the same batch starts at once. A later one means that the turn has moved on.
    static let batch = 1.0
    static let farewell = 1.6
    /// How long a session that was cleared or resumed waits for the one that takes its place.
    static let handover = 2.0
    /// How long the end of a subagent is remembered. No hook is on its way for longer.
    static let helperMemory = 60.0
    /// Starts a subagent. Older versions call it Task.
    static let helperTools: Set = ["Agent", "Task"]
    /// Asks by itself, and usually no permission is requested for it.
    static let question = "AskUserQuestion"

    mutating func follow(_ message: AgentMessage, at time: Double) {
        let before = activity, wasAwake = awake
        // Hooks run side by side, and an earlier one may finish later. It tells nothing new.
        let isLate = message.time < newest
        newest = max(newest, message.time)
        // Comes a minute after the end of a turn, when everything has been said
        let isReminder = message.event == .notification && message.notification == "idle_prompt" && !isBusy
        if !isReminder, message.event != .sessionEnd {
            heard = time
            isAsleep = false
            isForgotten = false
        }
        process = message.process ?? process
        terminal = message.terminal ?? terminal
        app = message.app ?? app
        if project.isEmpty { project = message.project }

        // Its last hooks may still be on their way
        if base == .leaving, message.event != .sessionStart, message.event != .userPromptSubmit { return }
        if let change = message.plan { follow(change, at: message.time) }
        if message.event == .permissionRequest {
            if !isLate || newest - message.time < Self.batch { ask(message) }
        } else if let agent = message.agent {
            followHelper(agent, message, at: time)
        } else if !isLate {
            followTurn(message, at: time)
        } else {
            // Too late to say what goes on now, but not too late to answer a request that was there before it
            settle(message)
            // Tools that start together overtake each other all the time, and one that is missed would look idle or never end
            if message.time > turnEdge { followCall(message) }
        }
        // Waiting for the person counts from the end of the turn
        if activity != before, !(before == .done && activity == .idle) { since = time }

        let isResult = !isLate && message.agent == nil && (message.event == .stop || message.event == .stopFailure)
        if isBusy {
            isCardOnly = false
            isRecalled = false
            resultAt = nil
        } else if isResult || awake != wasAwake, !isReminder, awake != .leaving {
            tell(at: time)
            resultAt = base == .done || base == .failed ? since : nil
        }
    }

    private mutating func follow(_ change: AgentPlan.Change, at time: Double) {
        guard time >= planListed else { return }
        if case .list = change { planListed = time }
        plan.apply(change)
        isPlanCurrent = time > turnEdge
    }

    /// The result begins anew for the one who has missed it, but its age stays true.
    mutating func tellAgain(at time: Double) {
        if base == .idle { base = .done }
        isAsleep = false
        since = resultAt ?? since
        tell(at: time)
    }

    mutating func tell(at time: Double) {
        toldAt = time
        isCardOnly = false
        isRecalled = false
    }

    private mutating func followHelper(_ agent: String, _ message: AgentMessage, at time: Double) {
        // Claude Code also runs agents of its own, without a type, and reports only their end
        let isReal = message.agentType?.isEmpty == false
        switch message.event {
        case .subagentStop:
            end([agent], at: message.time)
            requests.removeAll { $0.agent == agent }
        case .subagentStart:
            if isReal, message.time > endedHelpers[agent] ?? -.infinity { helpers[agent] = time }
        default:
            // The hook of its last tool may come after the word of its end. One that was woken up again works on later
            let hasEnded = endedHelpers[agent].map { message.time < $0 + Self.batch } ?? false
            if helpers[agent] != nil || isReal && !hasEnded { helpers[agent] = time }
            settle(message)
        }
    }

    private mutating func end(_ agents: [String], at time: Double) {
        endedHelpers = endedHelpers.filter { newest - $0.value < Self.helperMemory }
        for agent in agents {
            helpers[agent] = nil
            endedHelpers[agent] = time
        }
    }

    private mutating func followTurn(_ message: AgentMessage, at time: Double) {
        switch message.event {
        case .sessionStart:
            // The conversation was only made shorter, the work goes on
            guard message.source != "compact" else { return }
            endTurn(as: .ready, at: message.time)
            plan = AgentPlan()
            dismissHelpers()
            endsAt = nil

        case .userPromptSubmit:
            endTurn(as: .thinking, at: message.time)
            isPlanCurrent = false
            endsAt = nil
            turnStarted = time

        case .preToolUse:
            settle(message)
            guard message.tool != nil else { return }
            if turnStarted == nil { turnStarted = time }
            followCall(message)

        case .postToolUse, .postToolUseFailure:
            settle(message)
            followCall(message)

        case .notification:
            notice(message)

        case .stop:
            endTurn(as: .done, at: message.time)
            hasBackgroundTasks = message.hasBackgroundTasks
            if !hasBackgroundTasks { dismissHelpers() }

        case .stopFailure:
            endTurn(as: .failed, at: message.time)
            failure = message.failure ?? .unknown

        case .interrupt:
            // As long as its call lasts, Claude waits for a subagent, and Esc stops both. One in the background goes on.
            if calls.contains(where: { Self.helperTools.contains($0.tool) }) { dismissHelpers() }
            endTurn(as: .stopped, at: message.time)

        case .sessionEnd:
            if message.reason == "clear" || message.reason == "resume" {
                requests = []
                endsAt = time + Self.handover
            } else {
                leave(at: time)
            }

        case .permissionRequest, .subagentStart, .subagentStop:
            break
        }
    }

    mutating func leave(at time: Double) {
        guard base != .leaving else { return }
        endTurn(as: .leaving, at: newest)
        dismissHelpers()
        isAsleep = false
        since = time
        endsAt = time + Self.farewell
    }

    /// The start or the end of a tool, in whatever order they come.
    private mutating func followCall(_ message: AgentMessage) {
        guard let tool = message.tool else { return }
        switch message.event {
        case .preToolUse:
            if let id = message.toolUse, endedCalls.remove(id) != nil { return }
            let place = calls.firstIndex { $0.time > message.time } ?? calls.endIndex
            calls.insert(Call(id: message.toolUse, tool: tool, time: message.time), at: place)
            if tool == Self.question, !requests.contains(where: { $0.agent == nil && $0.tool == tool }) { ask(message) }
        case .postToolUse, .postToolUseFailure:
            if let index = calls.lastIndex(where: { $0.id == message.toolUse && $0.tool == tool }) {
                calls.remove(at: index)
            } else if let id = message.toolUse {
                endedCalls.insert(id)
            }
        default:
            return
        }
        base = calls.last.map { .working(AgentWork(tool: $0.tool)) } ?? .thinking
    }

    private mutating func endTurn(as activity: Activity, at time: Double) {
        base = activity
        turnEdge = time
        calls = []
        endedCalls = []
        failure = nil
        hasBackgroundTasks = false
        turnStarted = nil
        requests.removeAll { $0.agent == nil }
    }

    /// Subagents that are stopped together with Claude say nothing about it.
    private mutating func dismissHelpers() {
        end(Array(helpers.keys), at: newest)
        requests.removeAll { $0.agent != nil }
    }

    private mutating func ask(_ message: AgentMessage) {
        let isKnown = if message.event == .notification || message.tool == nil {
            // Comes some seconds after the request, tells about the same thing and does not say who asks
            !requests.isEmpty
        } else {
            message.event == .permissionRequest && message.tool == Self.question
                && requests.contains { $0.agent == message.agent && $0.tool == message.tool }
        }
        if !isKnown { requests.append(Request(agent: message.agent, tool: message.tool, time: message.time)) }
    }

    /// Nobody reports the answer of the person, only what happens after it.
    private mutating func settle(_ message: AgentMessage) {
        switch message.event {
        case .preToolUse:
            requests.removeAll { $0.agent == message.agent && message.time - $0.time > Self.batch }
        case .postToolUse, .postToolUseFailure:
            // Two calls of one tool may wait side by side. Their requests look the same, so any one of them will do
            let own = requests.indices.filter { requests[$0].agent == message.agent && requests[$0].time <= message.time }
            let answered = own.first { requests[$0].tool == message.tool } ?? own.first { requests[$0].tool == nil }
            if let answered { requests.remove(at: answered) }
        default:
            break
        }
    }

    private mutating func notice(_ message: AgentMessage) {
        switch message.notification {
        // Not "agent_needs_input": it is about other sessions, and nobody would tell when they have their answer
        case "permission_prompt", "elicitation_dialog", "elicitation_url_dialog":
            ask(message)
        case "elicitation_complete", "elicitation_response":
            requests.removeAll { $0.agent == nil && $0.tool == nil }
        case "idle_prompt":
            // Old versions say nothing when Esc is pressed, and then this is the first sign that the turn is over.
            // It does not come while a subagent still works in the background
            guard base != .failed else { return }
            endTurn(as: base == .done ? .done : .idle, at: message.time)
            dismissHelpers()
        default:
            break
        }
    }
}
