/// What the character does. A drawing does not have to know all of these, see `stand`.
public enum AgentPose: String, CaseIterable, Sendable {
    case enter
    case sit
    case think
    case sniff
    case dig
    case run
    case look
    case work
    /// Barks and calls.
    case ask
    /// Has called and waits quietly.
    case wait
    /// Wags and brings the ball.
    case done
    case ball
    case fail
    case halt
    case sleep
    case leave

    /// The pose to show instead when the drawing lacks this one.
    var stand: AgentPose? {
        switch self {
        case .sit: nil
        case .sniff, .dig, .run, .look: .work
        case .work: .think
        case .wait: .ask
        case .done: .ball
        case .fail: .sleep
        case .leave: .done
        case .enter, .think, .ask, .ball, .halt, .sleep: .sit
        }
    }
}

extension AgentSession {
    public var pose: AgentPose {
        switch activity {
        case .ready: .enter
        case .thinking: .think
        case .working(.read): .sniff
        case .working(.edit): .dig
        case .working(.run): .run
        case .working(.web): .look
        case .working(.other): .work
        case .asking: .ask
        case .done: .done
        case .idle: .ball
        case .failed: .fail
        case .stopped: .halt
        case .asleep: .sleep
        case .leaving: .leave
        }
    }
}
