/// A live activity: something that goes on for a while and can stay in the closed island.
public enum ActivityKind: String, CaseIterable, Codable, Sendable {
    case agentSessions
    case nowPlaying
    case calendar
}

/// What the open card shows.
public enum CardPage: Hashable, Sendable {
    /// The date and the time, when there is nothing else.
    case clock
    case activity(ActivityKind)
    /// Music on the left, the calendar on the right.
    case duo

    public func shows(_ kind: ActivityKind) -> Bool {
        switch self {
        case .clock: false
        case .activity(let shown): shown == kind
        case .duo: kind == .nowPlaying || kind == .calendar
        }
    }
}

/// What the card shows when nothing goes on. While something does, it is the last page.
public enum IdleActivity: String, CaseIterable, Codable, Sendable {
    case mostRecent
    case nothing
    case playing
    case calendar
    case duo
}

public enum AlertKind: String, CaseIterable, Codable, Sendable {
    case battery
    case device
    case focus
    case calendar
}

public struct HUD: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case volume
        case brightness
        case keyboardLight
    }

    public enum Limit: Sendable {
        case lower
        case upper
    }

    public var kind: Kind
    /// From 0 to 1.
    public var level: Double
    public var isMuted: Bool
    public var output: SoundOutput
    /// Set when the key was pressed although the value could not go any further.
    public var limit: Limit?

    public init(kind: Kind, level: Double, isMuted: Bool = false, output: SoundOutput = .speaker, limit: Limit? = nil) {
        self.kind = kind
        self.level = min(max(level, 0), 1)
        self.isMuted = isMuted
        self.output = output
        self.limit = limit
    }
}

/// Something short that is shown on top of whatever the island does.
public enum Overlay: Equatable, Sendable {
    case hud(HUD)
    case alert(AlertKind)
    /// The closed island grows and tells the news of one activity.
    case peek(ActivityKind)
}

public enum Openness: Equatable, Sendable {
    case closed
    case hovered
    case open
}

/// A pending permission request. It calls for a few seconds and then waits quietly,
/// because the answer may take minutes.
public enum Attention: Equatable, Sendable {
    case none
    case calling
    case waiting
}

/// What a person would say the island is doing right now.
public enum IslandPhase: String, Sendable {
    case hidden
    case hover
    case compact
    case peek
    case hud
    case expanded
}

public enum SwipeDirection: String, CaseIterable, Sendable {
    case up
    case down
    case left
    case right

    public var opposite: SwipeDirection {
        switch self {
        case .up: .down
        case .down: .up
        case .left: .right
        case .right: .left
        }
    }
}

public enum IslandTimer: String, CaseIterable, Sendable {
    case close
    case reopen
    case openOnHover
    case overlay
    case calmDown
    case pulse
    case endPreview
}

public enum IslandEvent: Equatable, Sendable {
    public enum Preview: Equatable, Sendable {
        case hover
        case open
    }

    case pointerEntered
    case pointerExited
    case clicked
    case clickedOutside
    case escapePressed
    case swiped(SwipeDirection)

    case activityStarted(ActivityKind)
    /// Something worth showing happened, for example a new track. Not every small update.
    case activityChanged(ActivityKind)
    case activityEnded(ActivityKind)
    /// Whether the card would have something to show even without the activity: a paused track, the next event.
    case contentChanged(ActivityKind, isThere: Bool)
    case pagePicked(CardPage)
    case agentRows(Int)
    case agentPreview(AgentPreview.Display?)
    case attentionRequested
    case attentionResolved
    case overlay(Overlay, seconds: Double)

    case timerFired(IslandTimer)
    case preview(Preview)
    case paused(Bool)
    /// Briefly means that it is over in a moment, and the news wait for that instead of being lost.
    case concealed(Bool, briefly: Bool = false)
    /// A video fills the screen, or it does not any more.
    case video(Bool)
}

public enum IslandEffect: Equatable, Sendable {
    public enum Haptic: Sendable {
        case bump
        case trigger
    }

    public enum Skip: CaseIterable, Sendable {
        case next
        case previous
    }

    case startTimer(IslandTimer, Double)
    case cancelTimer(IslandTimer)
    case haptic(Haptic)
    case takeKeyboard
    case releaseKeyboard
    case push(HUD.Limit)
    /// The whole island swells for a moment to call the person.
    case pulse
    case skipTrack(Skip)
    /// The person wants to see the sessions that have left the island but not the card.
    case recallSessions
}

/// The settings that change how the island behaves, and its pauses.
public struct IslandRules: Equatable, Sendable {
    public enum Swipe: String, CaseIterable, Sendable {
        case toggleOpen
        case cycleActivity
        case dismissActivity
        case skipMedia
    }

    public var expandOnHover = false
    public var idle = IdleActivity.mostRecent
    public var swipes = Set(Swipe.allCases)
    /// Where the player that plays now can go. A live stream has no next track.
    public var skips = Set(IslandEffect.Skip.allCases)

    public var hoverCloseDelay = 0.06
    public var cardCloseDelay = 0.3
    /// How long after the card starts to close the returning pointer still opens it again.
    public var reopenWindow = 0.35
    public var openOnHoverDelay = 0.18
    public var attentionPulse = 4.0
    public var pulsePause = 1.0
    public var previewDuration = 1.4

    public init() {}
}
