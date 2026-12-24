import AppIntents
import LiveNotchCore

/// The filter a person adds to a Focus in System Settings. It is the only way to learn which Focus is on
/// without access to the whole disk.
struct FocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Tell about this Focus"
    static let description: IntentDescription? = IntentDescription("Live Notch shows in the island when this Focus turns on or off.")

    // Both have to be optional: when a Focus ends, macOS sends the same filter with nothing in it
    @Parameter(title: "Mode") var choice: FocusChoice?
    @Parameter(title: "Name") var name: String?

    var mode: FocusMode? { FocusMode(filter: choice?.kind, name: name) }

    var displayRepresentation: DisplayRepresentation {
        guard let mode else { return DisplayRepresentation(title: "Choose a mode") }
        return DisplayRepresentation(title: mode.name.map { "\($0)" } ?? mode.kind.title)
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        FocusReports.shared.receive(mode)
        return .result()
    }
}

/// The same list as in the core. The system reads it from the sources of the app and does not look into libraries.
enum FocusChoice: String, AppEnum {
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

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Mode")
    static let caseDisplayRepresentations: [FocusChoice: DisplayRepresentation] = [
        .doNotDisturb: DisplayRepresentation(title: "Do Not Disturb"),
        .sleep: DisplayRepresentation(title: "Sleep"),
        .work: DisplayRepresentation(title: "Work"),
        .personal: DisplayRepresentation(title: "Personal"),
        .driving: DisplayRepresentation(title: "Driving"),
        .fitness: DisplayRepresentation(title: "Fitness"),
        .gaming: DisplayRepresentation(title: "Gaming"),
        .mindfulness: DisplayRepresentation(title: "Mindfulness"),
        .reading: DisplayRepresentation(title: LocalizedStringResource("focus.reading", defaultValue: "Reading")),
        .other: DisplayRepresentation(title: "Other")
    ]

    var kind: FocusMode.Kind {
        switch self {
        case .doNotDisturb: .doNotDisturb
        case .sleep: .sleep
        case .work: .work
        case .personal: .personal
        case .driving: .driving
        case .fitness: .fitness
        case .gaming: .gaming
        case .mindfulness: .mindfulness
        case .reading: .reading
        case .other: .other
        }
    }
}

/// macOS may call the filter before the app has finished launching, so the last word waits here.
@MainActor
final class FocusReports {
    static let shared = FocusReports()

    private var early: FocusMode??
    var received: ((FocusMode?) -> Void)? {
        didSet {
            guard let received, let early else { return }
            self.early = nil
            received(early)
        }
    }

    func receive(_ mode: FocusMode?) {
        if let received { received(mode) } else { early = .some(mode) }
    }
}
