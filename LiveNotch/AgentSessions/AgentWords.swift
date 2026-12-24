import LiveNotchCore
import SwiftUI

extension AgentSession {
    /// What it does, in a few words.
    var status: LocalizedStringResource {
        switch activity {
        case .ready: "Ready"
        case .thinking: "Thinking"
        case .working(.read): "Reading"
        case .working(.edit): "Editing"
        case .working(.run): "Running a command"
        case .working(.web): "Looking on the web"
        case .working(.other): "Working"
        case .asking where tool == "AskUserQuestion": "Has a question for you"
        case .asking where tool != nil: "Needs your permission"
        case .asking: "Waits for your answer"
        case .done where hasBackgroundTasks: "Done, background tasks go on"
        case .done: "Done"
        case .idle: "Waits for you"
        case .failed: failure?.words ?? "Stopped by an error"
        case .stopped: "Stopped"
        case .asleep: "Asleep"
        case .leaving: "Bye"
        }
    }

    /// The same for the narrow line under the closed island.
    var headline: LocalizedStringResource { activity == .done ? "Done" : status }

    /// The tool as the person knows it. A tool of a server carries the whole way to it in its name.
    var toolName: String? {
        guard let tool, tool != "AskUserQuestion" else { return nil }
        return tool.hasPrefix("mcp__") ? tool.components(separatedBy: "__").last : tool
    }

    var symbol: String {
        switch activity {
        case .ready: "circle.fill"
        case .thinking: "ellipsis"
        case .working(.read): "magnifyingglass"
        case .working(.edit): "pencil"
        case .working(.run): "terminal.fill"
        case .working(.web): "globe"
        case .working(.other): "wrench.and.screwdriver.fill"
        case .asking: "hand.raised.fill"
        case .done, .idle: "checkmark"
        case .failed: "exclamationmark.triangle.fill"
        case .stopped: "stop.fill"
        case .asleep: "moon.fill"
        case .leaving: "hand.wave.fill"
        }
    }

    var tint: Color {
        switch activity {
        case .asking: .orange
        case .failed: Color(red: 1, green: 0.42, blue: 0.38)
        case .done: Color(red: 0.42, green: 0.85, blue: 0.5)
        case .thinking, .working: .white.opacity(0.85)
        case .ready, .idle, .stopped, .asleep, .leaving: .white.opacity(0.4)
        }
    }
}

extension AgentFailure {
    fileprivate var words: LocalizedStringResource {
        switch self {
        case .rateLimit: "The usage limit is reached"
        case .signIn, .organization, .cloud: "Needs you to sign in again"
        case .hold, .billing: "There is a problem with the account"
        case .server: "The server does not answer"
        case .length: "The answer was too long"
        case .request, .model, .unknown: "Stopped by an error"
        }
    }
}
