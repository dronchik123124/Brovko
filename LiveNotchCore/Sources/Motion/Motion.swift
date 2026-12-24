import Foundation

/// Speed and bounce of one kind of movement, as set on the Motion page.
public struct MotionTuning: Codable, Equatable, Sendable {
    public static let speedRange: ClosedRange<Double> = 0.5...2
    public static let bounceRange: ClosedRange<Double> = 0...0.6

    /// 1 is the normal pace, 2 is twice as fast.
    public var speed: Double
    public var bounce: Double

    public init(speed: Double = 1, bounce: Double) {
        self.speed = speed
        self.bounce = bounce
    }
}

public struct MotionTunings: Codable, Equatable, Sendable {
    public var hover: MotionTuning
    public var open: MotionTuning
    public var hud: MotionTuning
    public var edge: MotionTuning

    public init(hover: MotionTuning, open: MotionTuning, hud: MotionTuning, edge: MotionTuning) {
        self.hover = hover
        self.open = open
        self.hud = hud
        self.edge = edge
    }
}

public enum MotionPreset: String, CaseIterable, Codable, Sendable {
    case calm
    case standard
    case bouncy
    case custom

    /// Custom starts from the standard feel until the person moves a slider.
    public var tunings: MotionTunings {
        switch self {
        case .calm:
            MotionTunings(
                hover: MotionTuning(speed: 0.9, bounce: 0.12),
                open: MotionTuning(speed: 0.85, bounce: 0.05),
                hud: MotionTuning(speed: 0.9, bounce: 0.08),
                edge: MotionTuning(speed: 0.9, bounce: 0.25)
            )
        case .standard, .custom:
            MotionTunings(
                hover: MotionTuning(bounce: 0.35),
                open: MotionTuning(bounce: 0.22),
                hud: MotionTuning(bounce: 0.25),
                edge: MotionTuning(bounce: 0.45)
            )
        case .bouncy:
            MotionTunings(
                hover: MotionTuning(speed: 1.05, bounce: 0.5),
                open: MotionTuning(speed: 1.05, bounce: 0.36),
                hud: MotionTuning(speed: 1.05, bounce: 0.42),
                edge: MotionTuning(bounce: 0.58)
            )
        }
    }
}

public struct MotionSettings: Codable, Equatable, Sendable {
    public var preset: MotionPreset
    public var custom: MotionTunings

    public init(preset: MotionPreset = .standard, custom: MotionTunings = MotionPreset.standard.tunings) {
        self.preset = preset
        self.custom = custom
    }

    public var tunings: MotionTunings { preset == .custom ? custom : preset.tunings }
}

/// Every number that shapes a movement lives here. Views and windows only say what kind of move it is.
public struct Motion: Equatable, Sendable {
    public enum Move: String, CaseIterable, Sendable {
        case hoverIn
        case hoverOut
        case open
        case close
        case hudIn
        case hudOut
        /// An activity goes away by itself. Nobody has pulled the island, so it needs more time to be noticed.
        case leave
        case bar
        case push
        /// The shape chases the fingers during a swipe.
        case follow
        /// A button inside the card goes down and comes back up.
        case press
        /// The cover of the next track comes from the back of the old one.
        case coverTurn
        /// The model of a device comes round from its back.
        case deviceTurn
        case contentIn
        case contentOut
    }

    public var tunings: MotionTunings
    public var reduceMotion: Bool

    public init(_ settings: MotionSettings = MotionSettings(), reduceMotion: Bool = false) {
        tunings = settings.tunings
        self.reduceMotion = reduceMotion
    }

    public static let hoverGrowth = (width: 12.0, height: 4.0)

    /// The content waits for the shape to make room, and leaves before the shape closes over it.
    public var contentDelay: Double { reduceMotion ? 0 : 0.06 / tunings.open.speed }
    public var closeDelay: Double { reduceMotion ? 0 : 0.04 / tunings.open.speed }
    /// Before it leaves, the island swells a little, as if somebody had pulled it.
    public var leaveDelay: Double { reduceMotion ? 0 : 0.1 / tunings.hud.speed }
    public var leaveVelocity: Double { reduceMotion ? 0 : 90 * tunings.hud.speed }
    /// So small that the pictures beside the camera end up under it.
    public var leavingContentScale: Double { reduceMotion ? 1 : 0.66 }
    public var hiddenContentBlur: Double { reduceMotion ? 0 : 8 }
    public var hiddenContentScale: Double { reduceMotion ? 1 : 0.92 }
    public var pressedScale: Double { reduceMotion ? 1 : 0.88 }
    public var pressedOpacity: Double { reduceMotion ? 0.6 : 1 }
    /// One picture or text gives way to another in the same place.
    public static let fade = 0.25
    /// How strongly a turning cover narrows towards the back. From 0, flat, to 1.
    public static let coverDepth = 0.45
    /// A device starts to turn when its notice is no longer blurred, or half of the turn would be lost.
    public static let turnDelay = 0.09

    /// How far a key press at the limit can stretch the island, and how hard one press pushes.
    public static let pushLimit = 16.0
    public var pushVelocity: Double { reduceMotion ? 0 : 230 * tunings.edge.speed }

    /// How hard the island swells when it calls the person.
    public var pulseVelocity: Double { reduceMotion ? 0 : 150 * tunings.edge.speed }

    static let pullLimit = 72.0

    public func spring(for move: Move) -> SpringCurve {
        if reduceMotion {
            let isQuick = move == .contentOut || move == .follow
            return SpringCurve(duration: isQuick ? 0.15 : 0.25, bounce: 0)
        }
        return switch move {
        case .hoverIn: curve(0.35, tunings.hover)
        case .hoverOut: curve(0.32, tunings.hover, bounce: 0.6)
        case .open: curve(0.45, tunings.open)
        case .close: curve(0.38, tunings.open, bounce: 0.55)
        case .hudIn: curve(0.35, tunings.hud)
        case .hudOut: curve(0.36, tunings.hud, bounce: 0.5)
        case .leave: curve(0.62, tunings.hud, bounce: 0.6)
        case .bar: SpringCurve(duration: 0.30 / tunings.hud.speed, bounce: 0.10)
        case .push: curve(0.40, tunings.edge)
        case .follow: SpringCurve(duration: 0.14, bounce: 0)
        case .press: SpringCurve(duration: 0.25, bounce: 0.3)
        case .coverTurn: SpringCurve(duration: 0.55, bounce: 0.18)
        case .deviceTurn: SpringCurve(duration: 1.6, bounce: 0)
        case .contentIn: SpringCurve(duration: 0.32 / tunings.open.speed, bounce: 0)
        case .contentOut: SpringCurve(duration: 0.17 / tunings.open.speed, bounce: 0)
        }
    }

    private func curve(_ duration: Double, _ tuning: MotionTuning, bounce share: Double = 1) -> SpringCurve {
        SpringCurve(duration: duration / max(tuning.speed, 0.1), bounce: tuning.bounce * share)
    }
}
