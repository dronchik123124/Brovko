/// The whole state of one island. It has three independent parts: the live activities,
/// how far the island is open, and a short overlay on top. A flat list of states could not say
/// "a volume change over an open card while a permission is pending".
public struct IslandState: Equatable, Sendable {
    /// The most recent one comes first.
    public internal(set) var activities: [ActivityKind] = []
    public internal(set) var openness: Openness = .closed
    public internal(set) var overlay: Overlay?

    public internal(set) var attention: Attention = .none
    public internal(set) var isPointerInside = false
    public internal(set) var holdsKeyboard = false
    public internal(set) var isPaused = false
    public internal(set) var isConcealed = false

    var tucked: Set<ActivityKind> = []
    var chosen: ActivityKind?
    var openedActivity: ActivityKind?
    var waitingOverlay: Waiting?
    var overlaySeconds = 0.0
    var isPreview = false
    public internal(set) var canReopen = false

    struct Waiting: Equatable, Sendable {
        var overlay: Overlay
        var seconds: Double
    }

    public init() {}

    public var phase: IslandPhase {
        if isPaused { return .hidden }
        if openness == .open { return .expanded }
        switch overlay {
        case .hud: return .hud
        case .alert, .peek: return .peek
        case nil: break
        }
        if visibleActivity != nil { return .compact }
        return openness == .hovered ? .hover : .hidden
    }

    /// The pointer lifts any closed shape a little, not only the empty notch.
    public var isRaised: Bool { openness == .hovered && !isPaused && !isConcealed }

    /// The activity shown while the island is closed.
    public var visibleActivity: ActivityKind? {
        guard !isPaused, !isConcealed else { return nil }
        if attention != .none { return .agentSessions }
        let candidates = activities.filter { !tucked.contains($0) }
        if let chosen, candidates.contains(chosen) { return chosen }
        return candidates.first
    }

    /// The activity shown in the open card. Without one the card shows the idle page.
    public var cardActivity: ActivityKind? { openness == .open ? openedActivity : nil }

    /// Whether a swipe would do anything right now. The shape should not follow fingers that lead nowhere.
    public func responds(to swipe: SwipeDirection, rules: IslandRules) -> Bool {
        var trial = self
        return !trial.handle(.swiped(swipe), rules: rules).isEmpty
    }

    public mutating func handle(_ event: IslandEvent, rules: IslandRules) -> [IslandEffect] {
        switch event {
        case .pointerEntered, .pointerExited, .clicked, .clickedOutside, .escapePressed:
            handlePointer(event, rules: rules)
        case .swiped(let direction):
            swipe(direction, rules: rules)
        case .activityStarted, .activityChanged, .activityEnded, .attentionRequested, .attentionResolved:
            handleActivity(event, rules: rules)
        case .overlay(let overlay, let seconds):
            show(overlay, seconds: seconds)
        case .timerFired(let timer):
            fire(timer, rules: rules)
        case .preview(let preview):
            play(preview, rules: rules)
        case .paused(let paused):
            hide(paused: paused, concealed: isConcealed)
        case .concealed(let concealed):
            hide(paused: isPaused, concealed: concealed)
        }
    }
}
