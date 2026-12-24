import Testing
@testable import LiveNotchCore

struct AgentSessionsTests {
    var sessions = AgentSessions()
    var now = 1000.0

    @discardableResult
    mutating func send(
        _ event: HookEvent, _ session: String = "a", after seconds: Double = 2, late: Double = 0, _ fill: (inout AgentMessage) -> Void = { _ in }
    ) -> [AgentSessions.Event] {
        let early = wait(seconds)
        var message = AgentMessage(event, session: session, time: now - late)
        message.project = "Shop"
        message.process = session == "a" ? 1 : session == "b" ? 2 : nil
        fill(&message)
        return early + sessions.receive(message, at: now)
    }

    @discardableResult
    mutating func tool(_ event: HookEvent, _ name: String, _ id: String = "t", agent: String? = nil, after seconds: Double = 2, late: Double = 0) -> [AgentSessions.Event] {
        send(event, after: seconds, late: late) {
            $0.tool = name
            $0.toolUse = event == .permissionRequest ? nil : id
            $0.agent = agent
            $0.agentType = agent.map { _ in "Explore" }
        }
    }

    @discardableResult
    mutating func wait(_ seconds: Double) -> [AgentSessions.Event] {
        let end = now + seconds
        var events: [AgentSessions.Event] = []
        while let next = sessions.nextCheck, next <= end {
            #expect(next >= now, "a moment that has passed would make the app ask without end")
            now = max(now, next)
            events += sessions.check(at: now)
        }
        now = end
        return events
    }

    var lead: AgentSession? { sessions.sessions.first }

    @Test mutating func aWholeTurn() {
        #expect(send(.sessionStart) == [.appeared])
        #expect(lead?.activity == .ready)
        #expect(send(.userPromptSubmit) == [.started])
        #expect(lead?.activity == .thinking)
        for (name, work) in [("Read", AgentWork.read), ("Edit", .edit), ("Bash", .run), ("WebSearch", .web), ("mcp__shop__orders", .other)] {
            tool(.preToolUse, name)
            #expect(lead?.activity == .working(work))
            #expect(lead?.tool == name)
            tool(.postToolUse, name)
            #expect(lead?.activity == .thinking)
        }
        let events = send(.stop)
        #expect(events.count == 1)
        guard case .finished = events.first else { return #expect(Bool(false)) }
        #expect(lead?.activity == .done)
    }

    @Test mutating func aRequestLastsUntilTheToolIsDone() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Bash")
        guard case .asked(let session) = tool(.permissionRequest, "Bash", after: 0.1).last else { return #expect(Bool(false)) }
        #expect(session.tool == "Bash")
        #expect(lead?.activity == .asking)
        // Tells about the same request once more
        #expect(send(.notification, after: 6) { $0.notification = "permission_prompt" } == [])
        #expect(tool(.postToolUse, "Bash", after: 40) == [.answered])
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aNotificationWithoutANameIsNoSecondRequest() {
        send(.userPromptSubmit)
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.permissionRequest, "Bash", agent: "x")
        #expect(send(.notification, after: 6) { $0.notification = "permission_prompt" } == [])
        #expect(tool(.postToolUse, "Bash", agent: "x") == [.answered])
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aNotificationMayBeTheOnlySignOfARequest() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Bash")
        // A command in the sandbox wants to go online
        #expect(send(.notification, after: 6) { $0.notification = "permission_prompt" }.contains { if case .asked = $0 { true } else { false } })
        #expect(tool(.postToolUse, "Bash") == [.answered])
    }

    @Test mutating func newsOfOtherSessionsAreNoRequest() {
        send(.userPromptSubmit)
        #expect(send(.notification) { $0.notification = "agent_needs_input" } == [])
        #expect(lead?.activity == .thinking)
    }

    @Test(arguments: [nil, "x"])
    mutating func twoRequestsForOneToolNeedTwoAnswers(agent: String?) {
        send(.userPromptSubmit)
        tool(.preToolUse, "WebFetch", "1", agent: agent)
        tool(.preToolUse, "WebFetch", "2", agent: agent, after: 0.02)
        tool(.permissionRequest, "WebFetch", agent: agent, after: 0.02)
        #expect(tool(.permissionRequest, "WebFetch", agent: agent, after: 0.02).contains { if case .asked = $0 { true } else { false } })
        #expect(send(.notification, after: 6) { $0.notification = "permission_prompt" } == [])
        #expect(tool(.postToolUse, "WebFetch", "1", agent: agent) == [])
        #expect(lead?.activity == .asking)
        #expect(tool(.postToolUse, "WebFetch", "2", agent: agent) == [.answered])
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func twoToolsThatEndTogetherMayBeReportedTheOtherWayRound() {
        send(.userPromptSubmit)
        tool(.preToolUse, "WebFetch", "1")
        tool(.preToolUse, "WebFetch", "2", after: 0.02)
        tool(.permissionRequest, "WebFetch", after: 0.02)
        tool(.permissionRequest, "WebFetch", after: 0.02)
        tool(.postToolUse, "WebFetch", "2")
        #expect(tool(.postToolUse, "WebFetch", "1", after: 0.01, late: 0.05) == [.answered])
        // But the end of a tool says nothing about a request that came after it
        tool(.preToolUse, "WebFetch", "3")
        tool(.permissionRequest, "WebFetch", after: 0.02)
        #expect(tool(.postToolUse, "WebFetch", "0", after: 0.01, late: 0.5) == [])
        #expect(lead?.activity == .asking)
    }

    @Test mutating func anotherToolOfTheSameBatchDoesNotAnswer() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Read", "1")
        tool(.preToolUse, "Bash", "2", after: 0.02)
        tool(.permissionRequest, "Bash", after: 0.02)
        tool(.preToolUse, "Grep", "3", after: 0.02)
        #expect(tool(.postToolUse, "Read", "1", after: 0.5) == [])
        #expect(lead?.activity == .asking)
        // A refusal is not reported, but then Claude goes on with something else
        #expect(tool(.preToolUse, "Edit", "4", after: 5) == [.answered])
        #expect(lead?.activity == .working(.edit))
    }

    @Test(arguments: [HookEvent.userPromptSubmit, .stop, .stopFailure, .interrupt, .sessionEnd])
    mutating func theEndOfATurnAnswersEverything(event: HookEvent) {
        send(.userPromptSubmit)
        tool(.permissionRequest, "Bash")
        #expect(send(event).contains(.answered))
        #expect(lead?.activity != .asking)
    }

    @Test mutating func requestsOfTwoSessionsAreAnsweredOneByOne() {
        tool(.permissionRequest, "Bash")
        #expect(send(.permissionRequest, "b") { $0.tool = "Edit" }.contains { if case .asked = $0 { true } else { false } })
        #expect(send(.stop, "b").contains(.answered) == false)
        #expect(send(.stop).contains(.answered))
    }

    @Test mutating func aSubagentAsksForItselfAndLeavesTheMainPictureAlone() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Task")
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.preToolUse, "Bash", agent: "x")
        #expect(lead?.activity == .working(.other))
        tool(.permissionRequest, "Bash", agent: "x")
        #expect(lead?.activity == .asking)
        #expect(tool(.postToolUse, "Bash", agent: "x") == [.answered])
        #expect(lead?.activity == .working(.other))
        #expect(lead?.helperCount == 1)
    }

    @Test(arguments: ["Task", "Agent"])
    mutating func escEndsASubagentThatClaudeWaitsFor(name: String) {
        send(.userPromptSubmit)
        tool(.preToolUse, name)
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.permissionRequest, "Bash", agent: "x")
        // It stops without a word of its own
        #expect(send(.interrupt) == [.answered])
        #expect(lead?.activity == .stopped)
        #expect(lead?.helperCount == 0)
        send(.userPromptSubmit)
        #expect(send(.stop).contains { if case .finished = $0 { true } else { false } })
    }

    @Test mutating func escLeavesASubagentInTheBackgroundAlone() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Agent")
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.postToolUse, "Agent")
        tool(.permissionRequest, "Bash", agent: "x")
        #expect(send(.interrupt) == [])
        #expect(lead?.activity == .asking)
        #expect(lead?.helperCount == 1)
        #expect(tool(.postToolUse, "Bash", agent: "x") == [.answered])
        #expect(lead?.activity == .stopped)
    }

    @Test(arguments: [HookEvent.stop, .sessionStart, .notification])
    mutating func whenNobodyWorksAnyMoreNobodyAsks(event: HookEvent) {
        send(.userPromptSubmit)
        tool(.preToolUse, "Task")
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.permissionRequest, "Bash", agent: "x")
        #expect(send(event) { $0.notification = "idle_prompt" }.contains(.answered))
        #expect(lead?.activity != .asking)
        #expect(lead?.helperCount == 0)
    }

    @Test mutating func aRequestFromTheBackgroundOutlivesTheTurn() {
        send(.userPromptSubmit)
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.permissionRequest, "Bash", agent: "x")
        #expect(send(.stop) { $0.hasBackgroundTasks = true } == [])
        #expect(lead?.activity == .asking)
        #expect(send(.subagentStop) { $0.agent = "x"; $0.agentType = "Explore" } == [.answered])
        #expect(lead?.activity == .done)
    }

    @Test mutating func subagentsAreCountedByNameAndNotByNumberOfEvents() {
        send(.userPromptSubmit)
        for agent in ["x", "y", "x"] { send(.subagentStart) { $0.agent = agent; $0.agentType = "Explore" } }
        #expect(lead?.helperCount == 2)
        // Claude Code runs agents of its own and tells only about their end
        for agent in ["own1", "own2", "x", "x"] { send(.subagentStop) { $0.agent = agent; $0.agentType = agent == "x" ? "Explore" : "" } }
        #expect(lead?.helperCount == 1)
        wait(AgentSessions.helperLife)
        #expect(lead?.helperCount == 0)
    }

    @Test(arguments: [HookEvent.subagentStop, .stop, .interrupt])
    mutating func aLateHookDoesNotBringBackASubagentThatHasEnded(end: HookEvent) {
        send(.userPromptSubmit)
        tool(.preToolUse, "Agent")
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        tool(.preToolUse, "Read", agent: "x")
        send(end) {
            $0.agent = end == .subagentStop ? "x" : nil
            $0.agentType = end == .subagentStop ? "Explore" : nil
        }
        #expect(lead?.helperCount == 0)
        tool(.postToolUse, "Read", agent: "x", after: 0.05, late: 0.1)
        #expect(lead?.helperCount == 0)
        send(.subagentStart, after: 0.05, late: 1) { $0.agent = "x"; $0.agentType = "Explore" }
        #expect(lead?.helperCount == 0)
    }

    @Test(arguments: [HookEvent.subagentStart, .preToolUse])
    mutating func aSubagentThatWasWokenUpCountsAgain(event: HookEvent) {
        send(.userPromptSubmit)
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        send(.subagentStop) { $0.agent = "x"; $0.agentType = "Explore" }
        #expect(lead?.helperCount == 0)
        tool(event, "Read", agent: "x")
        #expect(lead?.helperCount == 1)
    }

    @Test mutating func backgroundTasksKeepTheirPuppiesAfterTheTurn() {
        send(.userPromptSubmit)
        send(.subagentStart) { $0.agent = "x"; $0.agentType = "Explore" }
        send(.stop) { $0.hasBackgroundTasks = true }
        #expect(lead?.helperCount == 1)
        #expect(lead?.hasBackgroundTasks == true)
        send(.stop)
        #expect(lead?.helperCount == 0)
    }

    @Test mutating func aLateEventTellsNothingNew() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Bash")
        send(.stop)
        tool(.postToolUse, "Bash", after: 0.01, late: 0.5)
        #expect(lead?.activity == .done)
        // But a request that was overtaken by its neighbour still counts
        send(.userPromptSubmit)
        tool(.preToolUse, "Read", "2")
        tool(.permissionRequest, "Bash", after: 0.01, late: 0.05)
        #expect(lead?.activity == .asking)
    }

    @Test mutating func toolsThatStartTogetherMayBeReportedInAnyOrder() {
        send(.userPromptSubmit)
        tool(.preToolUse, "TaskUpdate", "quick")
        // Started a moment earlier, reported later, and works on after the quick one
        tool(.preToolUse, "Bash", "long", after: 0.01, late: 0.05)
        tool(.postToolUse, "TaskUpdate", "quick", after: 0.01)
        #expect(lead?.activity == .working(.run))
        tool(.postToolUse, "Bash", "long")
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aToolWhoseEndComesLateDoesNotComeBack() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Read", "1")
        tool(.preToolUse, "Bash", "2", after: 0.1)
        tool(.postToolUse, "Read", "1", after: 0.01, late: 0.05)
        #expect(lead?.activity == .working(.run))
        tool(.postToolUse, "Bash", "2")
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aToolWhoseEndComesBeforeItsStartIsOver() {
        send(.userPromptSubmit)
        tool(.postToolUse, "Read", "1")
        tool(.preToolUse, "Read", "1", after: 0.01, late: 0.05)
        #expect(lead?.activity == .thinking)
        // From the turn before
        send(.stop)
        send(.userPromptSubmit, after: 0.02)
        tool(.preToolUse, "Bash", "2", after: 0.01, late: 0.05)
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aLateQuestionIsAskedOnce() {
        send(.userPromptSubmit)
        tool(.preToolUse, "TaskUpdate", "1")
        #expect(tool(.preToolUse, "AskUserQuestion", "2", after: 0.01, late: 0.05).count == 1)
        #expect(tool(.permissionRequest, "AskUserQuestion", after: 0.05) == [])
        tool(.postToolUse, "TaskUpdate", "1", after: 0.01)
        #expect(lead?.activity == .asking)
        #expect(tool(.postToolUse, "AskUserQuestion", "2") == [.answered])
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func aShorterConversationIsStillTheSameTurn() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Bash")
        send(.sessionStart) { $0.source = "compact" }
        #expect(lead?.activity == .working(.run))
    }

    @Test mutating func aClearedSessionGivesItsPlaceToTheNextOne() {
        send(.sessionStart)
        #expect(send(.sessionEnd) { $0.reason = "clear" } == [])
        #expect(send(.sessionStart, "new", after: 0.3) { $0.process = 1; $0.source = "clear" } == [])
        #expect(sessions.sessions.map(\.id) == ["new"])
        #expect(!wait(5).contains(.vanished))
    }

    @Test mutating func saysGoodbyeBeforeItGoes() {
        send(.sessionStart)
        #expect(send(.sessionEnd) == [])
        #expect(lead?.activity == .leaving)
        #expect(wait(5) == [.vanished])
        #expect(send(.sessionEnd) == [])
        #expect(sessions.nextCheck == nil)
    }

    @Test mutating func aClosedTerminalEndsTheSession() {
        send(.userPromptSubmit)
        tool(.permissionRequest, "Bash")
        #expect(sessions.processEnded(1, at: now) == [.answered])
        #expect(lead?.activity == .leaving)
        // Following a process that is gone would report its end again and again
        #expect(sessions.processes.isEmpty)
        #expect(wait(5) == [.vanished])
    }

    @Test mutating func aSessionThatWasSilentForHoursSaysGoodbyeToo() {
        sessions.stay = 100_000
        sessions.idleDuration = 100_000
        send(.sessionStart)
        wait(20_000)
        #expect(sessions.processEnded(1, at: now) == [])
        #expect(wait(1) == [])
        #expect(lead?.activity == .leaving)
        #expect(wait(1) == [.vanished])
    }

    @Test mutating func aFinishedSessionLeavesTheIslandSoonAndTheCardLater() {
        send(.userPromptSubmit)
        send(.stop)
        let end = now
        #expect(wait(9) == [])
        #expect(lead?.activity == .done)
        #expect(wait(1) == [])
        #expect(lead?.activity == .idle)
        #expect(lead?.clockStart == end)
        #expect(wait(29) == [])
        #expect(lead?.activity == .idle)
        #expect(wait(1) == [])
        #expect(lead?.activity == .asleep)
        #expect(wait(29) == [])
        #expect(wait(1) == [.vanished])
        wait(end + sessions.stay - now - 1)
        #expect(sessions.sessions.count == 1)
        #expect(wait(1) == [])
        #expect(sessions.sessions.isEmpty)
        #expect(send(.userPromptSubmit) == [.appeared, .started])
        #expect(lead?.activity == .thinking)
    }

    @Test mutating func theReminderAboutAFinishedTurnChangesNothing() {
        sessions.stay = 90
        send(.userPromptSubmit)
        send(.stop)
        let end = now
        #expect(send(.notification, after: 60.5) { $0.notification = "idle_prompt" } == [])
        #expect(lead?.activity == .asleep)
        #expect(wait(end + sessions.farewell - now) == [.vanished])
        #expect(wait(end + sessions.stay - now) == [])
        #expect(sessions.sessions.isEmpty)
        #expect(send(.notification) { $0.notification = "idle_prompt" } == [])
        #expect(sessions.sessions.isEmpty)
    }

    @Test(arguments: [HookEvent.sessionStart, .interrupt, .stop])
    mutating func whatWaitsForNothingLeavesTheIsland(event: HookEvent) {
        send(.userPromptSubmit)
        #expect(wait(300) == [])
        send(event)
        #expect(wait(event == .stop ? sessions.farewell : sessions.idleDuration) == [.vanished])
        #expect(sessions.sessions.count == 1)
    }

    @Test mutating func anErrorStaysLongerThanAResult() {
        send(.userPromptSubmit)
        send(.stopFailure)
        #expect(wait(AgentSessions.errorLife - 1) == [])
        #expect(wait(1) == [.vanished])
        #expect(sessions.sessions.count == 1)
    }

    @Test mutating func aShortStayInTheCardDoesNotCutTheTimeInTheIsland() {
        sessions.stay = 20
        send(.userPromptSubmit)
        send(.stop)
        #expect(wait(sessions.farewell - 1) == [])
        #expect(wait(1) == [.vanished])
        #expect(sessions.sessions.isEmpty)
    }

    @Test mutating func closingAFinishedChatDoesNotBringTheIslandBack() {
        for reason in ["other", "clear"] {
            send(.userPromptSubmit)
            send(.stop)
            wait(sessions.farewell)
            #expect(send(.sessionEnd) { $0.reason = reason } == [])
            #expect(wait(5) == [])
            #expect(sessions.sessions.isEmpty)
        }
        send(.userPromptSubmit)
        send(.stop)
        wait(sessions.farewell)
        #expect(sessions.processEnded(1, at: now) == [])
        #expect(wait(5) == [])
    }

    @Test mutating func anotherAnswerWithoutAPromptIsNewsToo() {
        send(.userPromptSubmit)
        send(.stop) { $0.hasBackgroundTasks = true }
        #expect(send(.stop, after: 5) == [])
        #expect(wait(sessions.farewell) == [.vanished])
        let events = send(.stop)
        #expect(events.first == .appeared)
        #expect(events.contains { if case .finished = $0 { true } else { false } })
    }

    @Test mutating func aBackgroundAgentDoesNotBringAFinishedSessionBack() {
        send(.userPromptSubmit)
        tool(.subagentStart, "", agent: "x")
        send(.stop) { $0.hasBackgroundTasks = true }
        wait(sessions.farewell)
        #expect(tool(.preToolUse, "Bash", agent: "x") == [])
        #expect(tool(.permissionRequest, "Bash", agent: "x").first == .appeared)
        #expect(wait(600) == [])
        #expect(tool(.postToolUse, "Bash", agent: "x") == [.answered])
        #expect(wait(sessions.farewell) == [.vanished])
    }

    @Test mutating func aLongBuildIsNotSilence() {
        send(.userPromptSubmit)
        tool(.preToolUse, "Bash")
        wait(15 * 60)
        #expect(lead?.activity == .working(.run))
        // Esc on an old version leaves no trace at all
        wait(6 * 60)
        #expect(lead?.activity == .asleep || lead == nil)
    }

    @Test mutating func aRequestWaitsAsLongAsItsProcessLives() {
        tool(.permissionRequest, "Bash")
        #expect(wait(5 * 3600) == [])
        #expect(lead?.activity == .asking)
        send(.permissionRequest, "nobody") { $0.tool = "Bash" }
        wait(AgentSessions.unknownLife)
        #expect(sessions.sessions.map(\.id) == ["a"])
    }

    @Test mutating func oldVersionsShowEscByTheirIdlePrompt() {
        send(.userPromptSubmit)
        send(.notification, after: 60) { $0.notification = "idle_prompt" }
        #expect(lead?.activity == .idle)
    }

    @Test mutating func aQuestionNeedsThePersonToo() {
        send(.userPromptSubmit)
        #expect(tool(.preToolUse, "AskUserQuestion").contains { if case .asked = $0 { true } else { false } })
        #expect(tool(.permissionRequest, "AskUserQuestion", after: 0.1) == [])
        #expect(tool(.postToolUse, "AskUserQuestion") == [.answered])
    }

    @Test mutating func theMostImportantSessionComesFirst() {
        send(.sessionStart, "a")
        send(.userPromptSubmit, "b")
        #expect(sessions.sessions.map(\.id) == ["b", "a"])
        send(.userPromptSubmit, "c")
        #expect(sessions.sessions.map(\.id) == ["c", "b", "a"])
        // A tool of the other one does not make the picture jump between two projects
        send(.preToolUse, "b") { $0.tool = "Bash" }
        #expect(sessions.sessions.map(\.id) == ["c", "b", "a"])
        send(.stopFailure, "b")
        #expect(lead?.id == "b")
        send(.permissionRequest, "a") { $0.tool = "Bash" }
        #expect(sessions.sessions.map(\.id) == ["a", "b", "c"])
    }

    @Test mutating func anErrorIsForgottenWithTheNextTurn() {
        send(.userPromptSubmit)
        let events = send(.stopFailure) { $0.failure = .rateLimit }
        guard case .failed(let session) = events.last else { return #expect(Bool(false)) }
        #expect(session.failure == .rateLimit)
        send(.userPromptSubmit)
        #expect(lead?.failure == nil)
    }

    @Test mutating func randomEventsNeverLeaveAnythingStuck() {
        var random = SeededRandom(seed: 7)
        for _ in 0..<150 {
            sessions = AgentSessions()
            var isShown = false
            var isAsking = false
            func note(_ events: [AgentSessions.Event]) {
                for event in events {
                    switch event {
                    case .appeared: #expect(!isShown); isShown = true
                    case .vanished: #expect(isShown); isShown = false
                    case .asked: isAsking = true
                    case .answered: isAsking = false
                    default: break
                    }
                }
            }
            for _ in 0..<60 {
                let event = HookEvent.allCases.randomElement(using: &random)!
                let agent = [nil, nil, "x", "y"].randomElement(using: &random)!
                let tool = ["Bash", "Read", "AskUserQuestion", "Agent"].randomElement(using: &random)!
                let word = ["clear", "other", "compact", "startup"].randomElement(using: &random)!
                let type = ["idle_prompt", "permission_prompt", "agent_needs_input", "elicitation_dialog", "elicitation_complete"].randomElement(using: &random)!
                note(send(event, ["a", "b", "c"].randomElement(using: &random)!, after: .random(in: 0...30, using: &random), late: .random(in: 0...3, using: &random)) {
                    $0.tool = tool
                    $0.agent = agent
                    $0.agentType = agent
                    $0.notification = type
                    $0.reason = word
                    $0.source = word
                })
                #expect(isShown == sessions.isShown)
                #expect(isAsking == (lead?.activity == .asking))
                if Int.random(in: 0..<6, using: &random) == 0 { note(wait(.random(in: 0...900, using: &random))) }
            }
            note(sessions.processEnded(1, at: now))
            note(sessions.processEnded(2, at: now))
            note(wait(AgentSessions.unknownLife))
            #expect(!isShown)
            #expect(!isAsking)
            #expect(sessions.nextCheck == nil)
        }
    }
}
