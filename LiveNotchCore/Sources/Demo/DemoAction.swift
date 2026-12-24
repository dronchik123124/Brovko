/// One thing that happens on the small stage of an explanation. The app draws it, and the island hears of it through the cues.
public enum DemoAction: Equatable, Sendable {
    /// Where the drawn pointer goes.
    public enum Place: Sendable {
        case away
        case notch
        case card
    }

    /// What is on the drawn screen behind the island.
    public enum Scene: Sendable {
        case desktop
        case fullscreen
        case video
        case missionControl
        /// The window of the app that plays.
        case player
    }

    public enum Music: Equatable, Sendable {
        case play
        case pause
        case next
        case previous
        /// A track whose name has words in it that say nothing about the song.
        case playVideo
        case stop
    }

    public enum DeviceMoment: Sendable {
        case connected
        case disconnected
        case low
    }

    case pointer(Place)
    case click
    /// What the island hears. The fingers go the other way when the natural movement is off.
    case swipe(SwipeDirection)
    /// A key with the indicator it brings up.
    case press(HUD)
    case scene(Scene)
    case photograph
    /// Flips the drawn switch, see `DemoScript.toggle`.
    case turn(Bool)
    case music(Music)
    case battery(BatteryNews, level: Int)
    case device(Device.Kind, DeviceMoment)
    case focus(FocusMode.Kind, isOn: Bool, seconds: Double = 3)
    /// The sample event is close or begins.
    case event(CalendarNews.Moment, seconds: Double = 3)
    case session(DemoSession)
    case island(IslandEvent)
}

/// Something the island hears a moment after an action has begun: the pointer needs time to get there.
public struct DemoCue: Equatable, Sendable {
    public var delay: Double
    public var event: IslandEvent
}

extension DemoAction {
    /// How long the fingers rest on the trackpad before they move, and how long they move.
    public static let touch = (landing: 0.16, travel: 0.24)
    public static let travel = 0.42

    public var cues: [DemoCue] {
        func now(_ events: IslandEvent...) -> [DemoCue] { events.map { DemoCue(delay: 0, event: $0) } }
        switch self {
        case .pointer(.away): return [DemoCue(delay: 0.16, event: .pointerExited)]
        case .pointer: return [DemoCue(delay: Self.travel * 0.8, event: .pointerEntered)]
        case .click: return [DemoCue(delay: 0.09, event: .clicked)]
        case .swipe(let direction): return [DemoCue(delay: Self.touch.landing + Self.touch.travel * 0.7, event: .swiped(direction))]
        case .press(let hud): return [DemoCue(delay: 0.06, event: .overlay(.hud(hud), seconds: 1.5))]
        case .scene(.desktop): return now(.concealed(false), .video(false))
        case .scene(.fullscreen): return now(.concealed(true))
        case .scene(.missionControl): return now(.concealed(true, briefly: true))
        case .scene(.video): return now(.video(true))
        case .scene(.player): return now(.activityEnded(.nowPlaying))
        case .photograph, .turn: return []
        case .music(.play), .music(.playVideo): return now(.contentChanged(.nowPlaying, isThere: true), .activityStarted(.nowPlaying))
        case .music(.next), .music(.previous): return now(.activityChanged(.nowPlaying), .overlay(.peek(.nowPlaying), seconds: 2.4))
        // The island waits for a while before it lets a paused track go
        case .music(.pause): return []
        case .music(.stop): return now(.activityEnded(.nowPlaying), .contentChanged(.nowPlaying, isThere: false))
        case .battery: return now(.overlay(.alert(.battery), seconds: 3))
        case .device: return now(.overlay(.alert(.device), seconds: 3.4))
        case .focus(_, _, let seconds): return now(.overlay(.alert(.focus), seconds: seconds))
        case .event(_, let seconds):
            return now(.contentChanged(.calendar, isThere: true), .activityStarted(.calendar), .overlay(.alert(.calendar), seconds: seconds))
        case .session(let session): return session.events.map { DemoCue(delay: 0, event: $0) }
        case .island(let event): return now(event)
        }
    }

    /// What follows when the island asks for something, for example for the next track.
    public init?(answering effect: IslandEffect) {
        switch effect {
        case .skipTrack(.next): self = .music(.next)
        case .skipTrack(.previous): self = .music(.previous)
        case .recallSessions: self = .island(.activityStarted(.agentSessions))
        default: return nil
        }
    }
}
