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
    var keepsNews = false
    /// The island puts everything away by itself then, as a swipe to the left does, and only news come out for a moment.
    public internal(set) var isOverVideo = false
    /// The person has brought it back over the video.
    var isRecalled = false
    var isHushed: Bool { isOverVideo && !isRecalled }

    var tucked: Set<ActivityKind> = []
    var chosen: ActivityKind?
    var openedPage = CardPage.clock
    /// What has something to show in the card, in the island or not.
    var filled: Set<ActivityKind> = []
    /// What has left the island, the last one first.
    var ended: [ActivityKind] = []
    /// What comes back or gets its turn when the overlay on screen is gone. A request and an alert do not
    /// push each other out: the alert waits until the request has been read.
    var waitingPeek: Waiting?
    var waitingAlert: Waiting?
    var overlaySeconds = 0.0
    var isPreview = false
    var agentRows = 1
    var agentPreview: AgentPreview.Display?
    var previewsAgents: Bool { agentPreview != nil }
    public internal(set) var canReopen = false

    struct Waiting: Equatable, Sendable {
        var overlay: Overlay
        var seconds: Double
    }

    public init() {}

    /// An island that takes over from another one or joins it on a new screen. What was dismissed or chosen there stays so.
    public init(after other: IslandState) {
        agentRows = other.agentRows
        agentPreview = other.agentPreview
        activities = other.activities
        tucked = other.tucked
        chosen = other.chosen
        filled = other.filled
        ended = other.ended
        // It has called already
        attention = other.attention == .none ? .none : .waiting
    }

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
        if previewsAgents { return .agentSessions }
        // A request calls over a video too, but it does not stay there
        if isHushed { return attention == .calling ? .agentSessions : nil }
        if attention != .none { return .agentSessions }
        let candidates = activities.filter { !tucked.contains($0) }
        if let chosen, candidates.contains(chosen) { return chosen }
        return candidates.first
    }

    /// The activity whose picture is beside the camera. A peek brings its own for a moment.
    public var compactActivity: ActivityKind? {
        guard attention == .none || isHushed, case .peek(let kind) = overlay, activities.contains(kind) else { return visibleActivity }
        return kind
    }

    public var cardPage: CardPage? { openness == .open ? openedPage : nil }

    /// Everything the card can show, in the order of the swipes: what goes on, then what is left for quiet times.
    public func cardPages(_ rules: IslandRules) -> [CardPage] {
        var pages = activities.map(CardPage.activity)
        let sessions = CardPage.activity(.agentSessions)
        if previewsAgents, !pages.contains(sessions) { pages.insert(sessions, at: 0) }
        // They leave the island long before they are over, and there is no other place to find them
        if filled.contains(.agentSessions), !pages.contains(sessions) { pages.append(sessions) }
        guard let idle = idlePage(rules.idle), !pages.contains(idle) else { return pages }
        return pages + [idle]
    }

    private func idlePage(_ choice: IdleActivity) -> CardPage? {
        let hasMusic = filled.contains(.nowPlaying), hasEvents = filled.contains(.calendar)
        switch choice {
        case .nothing: return nil
        case .mostRecent: return ended.first { $0 != .agentSessions && filled.contains($0) }.map(CardPage.activity)
        case .playing: return hasMusic ? .activity(.nowPlaying) : nil
        case .calendar: return hasEvents ? .activity(.calendar) : nil
        case .duo:
            if hasMusic, hasEvents { return .duo }
            return hasMusic ? .activity(.nowPlaying) : hasEvents ? .activity(.calendar) : nil
        }
    }

    /// Whether a swipe would do anything right now. The shape should not follow fingers that lead nowhere.
    public func responds(to swipe: SwipeDirection, rules: IslandRules) -> Bool {
        var trial = self
        return !trial.handle(.swiped(swipe), rules: rules).isEmpty
    }

    public mutating func handle(_ event: IslandEvent, rules: IslandRules) -> [IslandEffect] {
        switch event {
        case .pointerEntered, .pointerExited, .clicked, .clickedOutside, .escapePressed, .pagePicked:
            handlePointer(event, rules: rules)
        case .swiped(let direction):
            swipe(direction, rules: rules)
        case .activityStarted, .activityChanged, .activityEnded, .contentChanged, .agentRows, .agentPreview, .attentionRequested, .attentionResolved:
            handleActivity(event, rules: rules)
        case .overlay(let overlay, let seconds):
            show(overlay, seconds: seconds)
        case .timerFired(let timer):
            fire(timer, rules: rules)
        case .preview(let preview):
            play(preview, rules: rules)
        case .paused(let paused):
            hide(paused: paused, concealed: isConcealed, briefly: keepsNews)
        case .concealed(let concealed, let briefly):
            hide(paused: isPaused, concealed: concealed, briefly: briefly)
        case .video(let isThere):
            watch(isThere)
        }
    }
}
