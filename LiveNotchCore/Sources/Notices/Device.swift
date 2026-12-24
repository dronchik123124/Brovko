/// A pair of headphones, a keyboard or something else that comes and goes.
public struct Device: Identifiable, Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case speaker
        case headphones
        case airPods
        case airPodsPro
        case airPodsMax
        case keyboard
        case mouse
        case trackpad
        case gameController

        public init(_ output: SoundOutput) {
            self = switch output {
            case .speaker: .speaker
            case .headphones: .headphones
            case .airPods: .airPods
            case .airPodsPro: .airPodsPro
            case .airPodsMax: .airPodsMax
            }
        }

        /// The name of an SF Symbol that exists on every supported macOS.
        public var symbol: String {
            switch self {
            case .speaker: "hifispeaker.fill"
            case .headphones: "headphones"
            case .airPods: "airpods"
            case .airPodsPro: "airpodspro"
            case .airPodsMax: "airpodsmax"
            case .keyboard: "keyboard.fill"
            case .mouse: "computermouse.fill"
            case .trackpad: "rectangle.and.hand.point.up.left.filled"
            case .gameController: "gamecontroller.fill"
            }
        }

        var isInput: Bool { [.keyboard, .mouse, .trackpad, .gameController].contains(self) }
    }

    public var id: String
    public var name: String
    public var kind: Kind
    public var charge: DeviceCharge

    public init(id: String, name: String, kind: Kind, charge: DeviceCharge = DeviceCharge()) {
        self.id = id
        self.name = name
        self.kind = kind
        self.charge = charge
    }
}

/// How full a device is, from 0 to 100. Whatever macOS does not say stays empty and is not shown.
public struct DeviceCharge: Equatable, Sendable {
    /// What a person wears or holds. The case is not one of them.
    public enum Part: CaseIterable, Sendable {
        case whole
        case left
        case right
    }

    public var whole: Int?
    public var left: Int?
    public var right: Int?
    public var box: Int?
    /// One earbud may lie in the case while the other one is in the ear.
    public var charging: Set<Part>

    public init(whole: Int? = nil, left: Int? = nil, right: Int? = nil, box: Int? = nil, charging: Set<Part> = []) {
        self.whole = whole
        self.left = left
        self.right = right
        self.box = box
        self.charging = charging
    }

    mutating func set(_ part: Part, to level: Int, isCharging: Bool) {
        switch part {
        case .whole: whole = level
        case .left: left = level
        case .right: right = level
        }
        if isCharging { charging.insert(part) }
    }

    /// A pair does not count once more as a whole.
    var levels: [Part: Int] {
        var levels: [Part: Int] = [:]
        levels[.left] = left
        levels[.right] = right
        if levels.isEmpty { levels[.whole] = whole }
        return levels
    }

    var levelsInUse: [Part: Int] { levels.filter { !charging.contains($0.key) } }

    /// The one number for the ring. The earbud that dies first decides. The case does not,
    /// and neither does the earbud that charges in it while the other one is in use.
    public var level: Int? { levelsInUse.values.min() ?? levels.values.min() }

    /// Nothing of it is in use.
    public var isCharging: Bool { !levels.isEmpty && levelsInUse.isEmpty }

    public var isEmpty: Bool { level == nil && box == nil }
}
