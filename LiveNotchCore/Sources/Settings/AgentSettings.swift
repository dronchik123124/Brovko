/// What the island does with Claude Code sessions.
public struct AgentSettings: Codable, Equatable, Sendable {
    /// Not shorter than the line that says what has happened.
    public static let idleRange: ClosedRange<Double> = 4...60
    public static let stayRange: ClosedRange<Double> = 1...60
    static let peekDuration = 3.5

    public var isOn = true
    /// Seconds the closed island shows that a session has finished, before it only waits.
    public var idleDuration = 10.0
    /// Minutes it can still be found in the card.
    public var stay = 3.0
    /// The closed island grows for a moment and says what has happened.
    public var peeksRequests = true
    public var peeksResults = true
    public var peeksFailures = true
    public var soundsRequests = false
    /// Off when other people can see the screen.
    public var showsProjects = true
    public var showsPuppies = true
    /// How far Claude's plan is, in the card.
    public var showsStep = true
    public var character = "claude"

    public init() {}

    public var peekDuration: Double { Self.peekDuration }

    mutating func clamp() {
        idleDuration = idleDuration.clamped(to: Self.idleRange)
        stay = stay.clamped(to: Self.stayRange)
        // The dog had the old name of the app
        if character == "brovko" { character = "dog" }
    }
}
