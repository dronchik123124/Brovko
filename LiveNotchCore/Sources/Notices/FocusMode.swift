/// A Focus as the person described it in the filter. macOS itself does not say which one is on.
public struct FocusMode: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case doNotDisturb
        case sleep
        case work
        case personal
        case driving
        case fitness
        case gaming
        case mindfulness
        case reading
        case other

        public var symbol: String {
            switch self {
            case .doNotDisturb: "moon.fill"
            case .sleep: "bed.double.fill"
            case .work: "briefcase.fill"
            case .personal: "person.fill"
            case .driving: "car.fill"
            case .fitness: "figure.run"
            case .gaming: "gamecontroller.fill"
            case .mindfulness: "figure.mind.and.body"
            case .reading: "book.fill"
            case .other: "moon.stars.fill"
            }
        }
    }

    public var kind: Kind
    /// Only when the person gave it one.
    public var name: String?

    public init(kind: Kind, name: String? = nil) {
        self.kind = kind
        self.name = name
    }

    /// An empty filter is what macOS sends when a Focus ends.
    public init?(filter kind: Kind?, name: String?) {
        let name = name?.split(whereSeparator: \.isWhitespace).joined(separator: " ") ?? ""
        guard kind != nil || !name.isEmpty else { return nil }
        self.init(kind: kind ?? .other, name: name.isEmpty ? nil : name)
    }
}

public struct FocusNews: Equatable, Sendable {
    public var mode: FocusMode
    public var isOn: Bool

    public init(mode: FocusMode, isOn: Bool) {
        self.mode = mode
        self.isOn = isOn
    }
}
