/// A short performance that explains one setting: what happens on the stage and when. The app plays it with the real
/// island, so it cannot show anything the island does not do.
public struct DemoScript: Sendable {
    public struct Step: Sendable {
        /// Seconds after the beginning of the step before.
        public var pause: Double
        public var action: DemoAction
    }

    /// Already so when the curtain rises.
    public var opening: [DemoAction]
    public var steps: [Step]
    /// How long the stage stays after the last step before everything begins again.
    public var rest: Double
    /// What the drawn switch changes.
    public var toggle: DemoToggle?
    public var rules = IslandRules()

    /// For a stage that is told what to do as it goes.
    public static let nothing = DemoScript(rest: 0, [])

    init(
        _ opening: [DemoAction] = [], toggle: DemoToggle? = nil, rules: IslandRules = IslandRules(), rest: Double,
        _ steps: [(pause: Double, action: DemoAction)]
    ) {
        self.opening = opening
        self.toggle = toggle
        self.rules = rules
        self.rest = rest
        self.steps = steps.map { Step(pause: $0.pause, action: $0.action) }
    }

    public var duration: Double { steps.reduce(rest) { $0 + $1.pause } }

    private func has(_ isWanted: (DemoAction) -> Bool) -> Bool { opening.contains(where: isWanted) || steps.contains { isWanted($0.action) } }

    public var hasFingers: Bool { has { if case .swipe = $0 { true } else { false } } }
    public var hasPointer: Bool { has { if case .pointer = $0 { true } else { false } } }

    /// The window that waits on the desktop for its part.
    public var scene: DemoAction.Scene? {
        for step in steps { if case .scene(let scene) = step.action, scene != .desktop { return scene } }
        return nil
    }

    /// The indicators of the keys that are pressed. One key is one picture, so the first of them is enough.
    public var key: HUD.Kind? {
        for step in steps { if case .press(let hud) = step.action { return hud.kind } }
        return nil
    }
}

/// A setting that is easiest to understand by turning it off and on.
public enum DemoToggle: CaseIterable, Sendable {
    case naturalSwipes
    case screenCapture
    case drawnNotch
    case outline
    case volumeKeys
    case brightnessKeys
    case volumePercent
    case brightnessPercent
    case wave
    case cleanTitles
    case focusName
    case eventNames
    case projectNames
    case helpers
    case plan

    public var field: WritableKeyPath<Preferences, Bool> {
        switch self {
        case .naturalSwipes: \.naturalSwipes
        case .screenCapture: \.hideFromScreenCapture
        case .drawnNotch: \.forceDrawnNotch
        case .outline: \.contrastOutline
        case .volumeKeys: \.volume.replacesSystem
        case .brightnessKeys: \.brightness.replacesSystem
        case .volumePercent: \.volume.showsPercent
        case .brightnessPercent: \.brightness.showsPercent
        case .wave: \.music.showsCompactWave
        case .cleanTitles: \.music.cleansTitles
        case .focusName: \.focus.showsName
        case .eventNames: \.calendar.showsTitles
        case .projectNames: \.agents.showsProjects
        case .helpers: \.agents.showsPuppies
        case .plan: \.agents.showsStep
        }
    }
}

extension Preferences {
    /// The looks the person has chosen, and everything else the way it comes. What a demonstration shows must not depend
    /// on what is turned off.
    public var onStage: Preferences {
        var stage = Preferences()
        stage.language = language
        stage.motion = motion
        stage.maximumWing = maximumWing
        stage.volume = volume
        stage.brightness = brightness
        stage.volume.replacesSystem = true
        stage.brightness.replacesSystem = true
        stage.music.slider = music.slider
        stage.devices.style = devices.style
        stage.agents.character = agents.character
        stage.focus.replacesWave = true
        return stage
    }
}
