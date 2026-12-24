import Testing
@testable import LiveNotchCore

struct AgentPlanTests {
    var sessions = AgentSessions()
    var now = 1000.0

    private mutating func send(_ event: HookEvent, _ plan: AgentPlan.Change? = nil, late: Double = 0) {
        now += 2
        var message = AgentMessage(event, session: "a", time: now - late)
        message.process = 1
        message.plan = plan
        if event == .postToolUse || event == .preToolUse { message.tool = "TodoWrite" }
        _ = sessions.receive(message, at: now)
    }

    /// The step as the card writes it.
    private var step: String? { sessions.sessions.first?.step.map { "\($0.number) of \($0.total)" } }

    private static func list(_ states: AgentPlan.State...) -> AgentPlan.Change {
        .list(states.map { .init(state: $0) })
    }

    private static let next = AgentPlan.Change.move(isNext: true, done: [], start: nil)

    @Test mutating func theStepFollowsThePlan() {
        send(.userPromptSubmit)
        #expect(step == nil)
        send(.postToolUse, Self.list(.current, .pending, .pending))
        #expect(step == "1 of 3")
        send(.postToolUse, Self.next)
        #expect(step == "2 of 3")
        send(.postToolUse, .move(isNext: false, done: [2], start: 3))
        #expect(step == "3 of 3")
        send(.permissionRequest)
        #expect(step == nil, "the request matters more")
        send(.preToolUse)
        #expect(step == "3 of 3")
        send(.stop)
        #expect(step == nil)
    }

    @Test mutating func aPlanOfAnotherTurnIsNotShownUntilItGoesOn() {
        send(.userPromptSubmit)
        send(.postToolUse, Self.list(.current, .pending, .pending))
        send(.stop)
        send(.userPromptSubmit)
        send(.preToolUse)
        #expect(step == nil)
        send(.postToolUse, Self.next)
        #expect(step == "2 of 3")
    }

    @Test mutating func nothingIsMadeUp() {
        send(.userPromptSubmit)
        send(.postToolUse, Self.next)
        #expect(step == nil, "the list came before Live Notch started")
        send(.postToolUse, .add(id: "4"))
        send(.postToolUse, .update(id: "4", state: .current))
        #expect(step == nil, "three tasks are missing")
        send(.postToolUse, Self.list(.completed, .pending, .pending))
        #expect(step == nil, "nothing goes on")
        send(.postToolUse, .move(isNext: false, done: [9], start: 0))
        #expect(step == nil)
    }

    @Test mutating func aLateMoveIsAlreadyInTheList() {
        send(.userPromptSubmit)
        send(.postToolUse, Self.list(.completed, .current, .pending))
        send(.postToolUse, Self.next, late: 3)
        #expect(step == "2 of 3")
    }

    @Test mutating func tasksComeOneByOne() {
        send(.userPromptSubmit)
        send(.postToolUse, .add(id: "1"))
        send(.postToolUse, .add(id: "2"))
        send(.postToolUse, .update(id: "1", state: .completed))
        send(.postToolUse, .update(id: "2", state: .current))
        #expect(step == "2 of 2")
        send(.postToolUse, .remove(id: "1"))
        #expect(step == "1 of 1")
        send(.postToolUse, .update(id: "2", state: .completed))
        send(.postToolUse, .add(id: "3"))
        send(.postToolUse, .update(id: "3", state: .current))
        #expect(step == "1 of 1")
    }
}
