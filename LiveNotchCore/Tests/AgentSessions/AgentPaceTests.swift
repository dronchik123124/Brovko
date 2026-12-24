import Testing
@testable import LiveNotchCore

struct AgentPaceTests {
    var sessions = AgentSessions()
    var pace = AgentPace()
    var changes: [(activity: AgentSession.Activity, time: Double)] = []
    var starts: Set<Double> = []

    mutating func look(at time: Double) {
        guard let row = pace.follow(sessions.sessions, at: time).first else { return }
        if changes.last?.activity != row.activity { changes.append((row.activity, time)) }
        starts.insert(row.since)
    }

    /// Like the app: wakes up by itself when the pace asks for it.
    mutating func send(_ event: HookEvent, _ tool: String? = nil, _ id: String? = nil, at time: Double) {
        while let next = pace.nextCheck, next <= time { look(at: next) }
        var message = AgentMessage(event, session: "a", time: time)
        message.process = 1
        message.tool = tool
        message.toolUse = id
        _ = sessions.receive(message, at: time)
        look(at: time)
    }

    @Test mutating func quickToolsDoNotMakeThePictureTwitch() {
        send(.userPromptSubmit, at: 100)
        // The real times of a turn: a plan, a short pause, a command of 12 s
        send(.preToolUse, "TaskUpdate", "1", at: 112.60)
        send(.postToolUse, "TaskUpdate", "1", at: 112.611)
        send(.preToolUse, "Bash", "2", at: 112.81)
        send(.postToolUse, "Bash", "2", at: 124.85)
        send(.stop, at: 124.9)
        #expect(changes.map(\.activity) == [.thinking, .working(.other), .working(.run), .thinking, .done])
        #expect(changes[2].time == 112.60 + AgentPace.hold)
        // The end is news and does not wait
        #expect(changes[4].time == 124.9)
    }

    @Test mutating func aRowOfQuickToolsOfOneKindIsOneFilm() {
        send(.userPromptSubmit, at: 100)
        for index in 0..<8 {
            let time = 110 + Double(index) * 0.3
            send(.preToolUse, "Read", "\(index)", at: time)
            send(.postToolUse, "Read", "\(index)", at: time + 0.01)
        }
        for (one, other) in zip(changes, changes.dropFirst()) { #expect(other.time - one.time >= AgentPace.hold) }
        #expect(starts.count == changes.count, "each picture begins once")
    }

    @Test mutating func aRequestDoesNotWait() {
        send(.userPromptSubmit, at: 100)
        send(.preToolUse, "Bash", "1", at: 100.1)
        send(.permissionRequest, "Bash", at: 100.2)
        #expect(changes.last?.activity == .asking)
        #expect(changes.last?.time == 100.2)
        #expect(pace.nextCheck == nil)
    }
}
