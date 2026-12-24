import Foundation

/// What the helper tells the app about one event.
///
/// Claude Code gives the helper much more than this: prompts, commands, contents of files, answers.
/// Only the fields named in `HookInput` are ever read, the rest is dropped together with the input.
/// The input of a tool is looked at only when the tool keeps the plan, see `PlanInput`.
public struct AgentMessage: Codable, Equatable, Sendable {
    public var event: HookEvent
    public var session: String
    /// When the helper started. Hooks run side by side, so the messages may come in another order.
    public var time: Double
    /// Only the name of the folder, never the way to it.
    public var project = ""
    public var tool: String?
    public var toolUse: String?
    public var notification: String?
    public var agent: String?
    public var agentType: String?
    public var source: String?
    public var reason: String?
    public var failure: AgentFailure?
    public var hasBackgroundTasks = false
    var plan: AgentPlan.Change?
    public var process: Int32?
    public var terminal: String?
    public var app: String?

    public init(_ event: HookEvent, session: String, time: Double) {
        self.event = event
        self.session = session
        self.time = time
    }

    /// Everything has to fit into one line that the socket takes at once.
    public static let sizeLimit = 4096
    private static let lengthLimit = 160

    /// - Parameters:
    ///   - input: what Claude Code wrote to the helper. Some versions leave it empty for background hooks.
    ///   - name: the event from the command line, for that case.
    public init?(input: Data, name: String?, environment: [String: String], folder: String, home: String, time: Double) {
        let input = (try? JSONDecoder().decode(HookInput.self, from: input)) ?? HookInput()
        guard
            let event = (input.event ?? name).flatMap(HookEvent.init(rawValue:)),
            let session = input.session ?? environment["CLAUDE_CODE_SESSION_ID"], !session.isEmpty
        else { return nil }
        self.init(event, session: Self.short(session), time: time)
        // The project folder stays the same when Claude goes to another one
        project = Self.name(of: environment["CLAUDE_PROJECT_DIR"] ?? input.folder ?? folder, home: home)
        tool = input.tool.map(Self.short)
        toolUse = input.toolUse.map(Self.short)
        agent = input.agent.map(Self.short)
        agentType = input.agentType.map(Self.short)
        hasBackgroundTasks = input.hasBackgroundTasks
        process = environment["CLAUDE_PID"].flatMap(Int32.init)
        terminal = environment["TERM_PROGRAM"].map(Self.short)
        app = environment["__CFBundleIdentifier"].map(Self.short)
        switch event {
        case .notification: notification = input.notification.map(Self.short)
        case .sessionStart: source = input.source.map(Self.short)
        case .sessionEnd, .interrupt: reason = input.reason.map(Self.short)
        // After a tool the same field holds what the tool printed
        case .postToolUse where input.agent == nil: plan = input.plan
        case .stopFailure: failure = input.error.flatMap(AgentFailure.init(rawValue:)) ?? .unknown
        default: break
        }
    }

    private static func short(_ text: String) -> String { String(text.prefix(lengthLimit)) }

    private static func name(of folder: String, home: String) -> String {
        let folder = (folder as NSString).standardizingPath
        // The name of the home folder is the name of the person
        if folder == (home as NSString).standardizingPath { return "~" }
        return short((folder as NSString).lastPathComponent)
    }
}

/// Why a turn ended badly. The words of the error itself are never read.
public enum AgentFailure: String, CaseIterable, Codable, Sendable {
    case rateLimit = "rate_limit"
    case signIn = "authentication_failed"
    case organization = "oauth_org_not_allowed"
    case hold = "account_on_hold"
    case billing = "billing_error"
    case request = "invalid_request"
    case model = "model_not_found"
    case server = "server_error"
    case length = "max_output_tokens"
    case cloud = "cloud_credential_error"
    case unknown
}

/// The only fields that are read. A field of an unexpected kind counts as missing and does not spoil the others.
private struct HookInput: Decodable {
    var event: String?
    var session: String?
    var folder: String?
    var tool: String?
    var toolUse: String?
    var notification: String?
    var agent: String?
    var agentType: String?
    var source: String?
    var reason: String?
    var error: String?
    var hasBackgroundTasks = false
    var plan: AgentPlan.Change?

    private enum Key: String, CodingKey {
        case event = "hook_event_name"
        case session = "session_id"
        case folder = "cwd"
        case tool = "tool_name"
        case toolUse = "tool_use_id"
        case notification = "notification_type"
        case agent = "agent_id"
        case agentType = "agent_type"
        case source, reason, error
        case backgroundTasks = "background_tasks"
        case toolInput = "tool_input"
        case toolResponse = "tool_response"
    }

    private struct TaskResponse: Decodable {
        struct Task: Decodable { var id: String }
        var task: Task
    }

    init() {}

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: Key.self)
        func text(_ key: Key) -> String? { try? fields.decodeIfPresent(String.self, forKey: key) }
        event = text(.event)
        session = text(.session)
        folder = text(.folder)
        tool = text(.tool)
        toolUse = text(.toolUse)
        notification = text(.notification)
        agent = text(.agent)
        agentType = text(.agentType)
        source = text(.source)
        reason = text(.reason)
        error = text(.error)
        // Only whether there are any, not what they are
        let tasks = try? fields.nestedUnkeyedContainer(forKey: .backgroundTasks)
        hasBackgroundTasks = tasks.map { !$0.isAtEnd } ?? false
        if let tool, PlanInput.tools.contains(tool), let input = try? fields.decode(PlanInput.self, forKey: .toolInput) {
            let created = tool == "TaskCreate" ? try? fields.decode(TaskResponse.self, forKey: .toolResponse) : nil
            plan = input.change(by: tool, task: created?.task.id)
        }
    }
}
