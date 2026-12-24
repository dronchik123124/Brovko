/// The list of steps that Claude keeps while it works. It is only ever repeated, never guessed:
/// what the app has not heard from the beginning is not shown.
struct AgentPlan: Equatable, Sendable {
    enum State: String, Codable, Sendable {
        case pending
        case current = "in_progress"
        case completed
    }

    struct Step: Codable, Equatable, Sendable {
        /// Only tasks have one, the steps of a list are known by their place.
        var id: String?
        var state: State
    }

    /// What one call of a plan tool does to the list.
    enum Change: Codable, Equatable, Sendable {
        case list([Step])
        /// The places count from 1.
        case move(isNext: Bool, done: [Int], start: Int?)
        case add(id: String)
        case update(id: String, state: State)
        case remove(id: String)
    }

    private(set) var steps: [Step] = []

    /// The first step that goes on, counted from 1.
    var current: Int? {
        steps.firstIndex { $0.state == .current }.map { $0 + 1 }
    }

    mutating func apply(_ change: Change) {
        switch change {
        case .list(let list):
            steps = list
        case .move(let isNext, let done, let start):
            if isNext {
                for index in steps.indices where steps[index].state == .current { steps[index].state = .completed }
                if let next = steps.firstIndex(where: { $0.state == .pending }) { steps[next].state = .current }
            }
            for place in done where steps.indices.contains(place - 1) { steps[place - 1].state = .completed }
            if let start, steps.indices.contains(start - 1) { steps[start - 1].state = .current }
        case .add(let id):
            if steps.allSatisfy({ $0.state == .completed }) {
                // Live Notch may have started in the middle, and then the total would be wrong
                guard !steps.isEmpty || id == "1" else { return }
                steps = []
            }
            steps.append(Step(id: id, state: .pending))
        case .update(let id, let state):
            guard let index = steps.firstIndex(where: { $0.id == id }) else { return }
            steps[index].state = state
        case .remove(let id):
            steps.removeAll { $0.id == id }
        }
    }
}

/// The plan tools: of the Claude app, of older versions of Claude Code and of newer ones.
/// Of their input only the states and the places of the steps are read, never what they are about.
struct PlanInput: Decodable {
    private static let appTool = "mcp__ccd_turn__update_plan"
    static let tools: Set = [appTool, "TodoWrite", "TaskCreate", "TaskUpdate"]
    /// All the steps have to fit into one message.
    private static let countLimit = 40

    private struct Item: Decodable {
        var status: String
    }

    private var items: [Item]?
    private var todos: [Item]?
    private var advance: Bool?
    private var done: [Int]?
    private var start: Int?
    private var taskId: String?
    private var status: String?

    /// - Parameter task: the number that a new task has been given.
    func change(by tool: String, task: String?) -> AgentPlan.Change? {
        switch tool {
        case Self.appTool:
            if let items { return Self.list(items) }
            guard advance == true || done != nil || start != nil else { return nil }
            return .move(isNext: advance == true, done: done ?? [], start: start)
        case "TodoWrite":
            return todos.flatMap(Self.list)
        case "TaskCreate":
            return task.map { .add(id: $0) }
        case "TaskUpdate":
            guard let taskId else { return nil }
            if status == "deleted" { return .remove(id: taskId) }
            return status.flatMap(AgentPlan.State.init(rawValue:)).map { .update(id: taskId, state: $0) }
        default:
            return nil
        }
    }

    private static func list(_ items: [Item]) -> AgentPlan.Change? {
        // Half of a list would give a wrong total
        guard items.count <= countLimit else { return nil }
        return .list(items.map { AgentPlan.Step(state: AgentPlan.State(rawValue: $0.status) ?? .pending) })
    }
}
