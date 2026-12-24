/// The moments of a Claude Code session that Live Notch asks to hear about.
public enum HookEvent: String, CaseIterable, Codable, Sendable {
    case sessionStart = "SessionStart"
    case userPromptSubmit = "UserPromptSubmit"
    case preToolUse = "PreToolUse"
    /// Nothing is reported when the person allows a tool. The end of that tool is the first sign of it.
    case postToolUse = "PostToolUse"
    case postToolUseFailure = "PostToolUseFailure"
    case permissionRequest = "PermissionRequest"
    case notification = "Notification"
    case subagentStart = "SubagentStart"
    case subagentStop = "SubagentStop"
    case stop = "Stop"
    case stopFailure = "StopFailure"
    case interrupt = "Interrupt"
    case sessionEnd = "SessionEnd"

    /// An older version meets every session with a warning about an event it does not know.
    public var since: ClaudeVersion? { self == .interrupt ? ClaudeVersion(2, 1, 335) : nil }

    /// Claude Code ignores this for an interrupt and may kill a background hook together with the session.
    public var runsInBackground: Bool { self != .interrupt && self != .sessionEnd }

    /// The events that every one of these versions knows. Nobody knows what an unknown version can do.
    public static func supported(by versions: [ClaudeVersion]) -> [HookEvent] {
        allCases.filter { event in
            guard let since = event.since else { return true }
            return versions.min().map { $0 >= since } ?? false
        }
    }
}
