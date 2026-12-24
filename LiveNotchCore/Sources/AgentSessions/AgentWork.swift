/// What kind of work a tool does. New tools come all the time, so an unknown one is simply work.
public enum AgentWork: String, CaseIterable, Sendable {
    case read
    case edit
    case run
    case web
    case other

    /// On a Mac Claude Code searches through Bash, and only its command would tell a search from a build.
    /// The command stays unread, so a search looks like running too.
    public init(tool: String) {
        self = switch tool {
        case "Read", "Grep", "Glob", "LS", "LSP", "NotebookRead": .read
        case "Edit", "Write", "MultiEdit", "NotebookEdit": .edit
        case "Bash", "BashOutput", "PowerShell", "KillShell", "Monitor": .run
        case "WebFetch", "WebSearch": .web
        default: .other
        }
    }
}
