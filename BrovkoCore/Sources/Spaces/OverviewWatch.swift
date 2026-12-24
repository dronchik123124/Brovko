/// Decides when the island makes room for Mission Control and when it comes back.
///
/// macOS does not announce either. There are hints that something is going on, the list of windows, and a witness:
/// a tiny window of ours that macOS hides in Mission Control like any other. The windows come first when it opens,
/// the witness is back first when it closes, and neither is believed alone for long. So whatever a new macOS
/// changes there, the island does not stay hidden for no reason.
public struct OverviewWatch: Equatable, Sendable {
    /// The windows come up a few milliseconds after the hint, or later on a busy Mac.
    static let looksAfterHint = [0.01, 0.03, 0.06, 0.1, 0.2]
    static let interval = 0.2
    /// The witness is hidden 0.3 s after the windows come up, over a fullscreen window 0.6 s.
    static let patience = 1.5
    /// The windows leave 0.4 s after the witness is back. A desktop that slides in meanwhile can hide it once more.
    static let farewell = 0.8

    /// Seconds, all from the same clock that the caller reads.
    public private(set) var lookAt: Double?
    public private(set) var isOpen = false

    private var isWitnessHidden: Bool
    private var looks = ArraySlice<Double>()
    private var overview: Seen?

    private struct Seen: Equatable {
        var start: Double
        var isConfirmed = false
        var witnessCameBack: Double?
    }

    public init(isWitnessHidden: Bool) { self.isWitnessHidden = isWitnessHidden }

    public mutating func hint(at time: Double) {
        looks = Self.looksAfterHint.dropFirst()
        planLook(at: time + Self.looksAfterHint[0])
    }

    /// Only a look can hide the island, never the witness alone: it is also out of sight while desktops slide.
    public mutating func witness(isHidden: Bool, at time: Double) {
        guard isHidden != isWitnessHidden else { return }
        isWitnessHidden = isHidden
        if isHidden {
            hint(at: time)
        } else {
            overview?.witnessCameBack = time
            isOpen = false
        }
    }

    public mutating func look(finds isThere: Bool, at time: Double) {
        lookAt = nil
        guard isThere else {
            overview = nil
            isOpen = false
            if let wait = looks.popFirst() { planLook(at: time + wait) }
            return
        }
        var seen = overview ?? Seen(start: time)
        if isWitnessHidden { seen.isConfirmed = true }
        let isLeaving = seen.witnessCameBack.map { time - $0 < Self.farewell } ?? false
        isOpen = !isLeaving && (isWitnessHidden || (!seen.isConfirmed && time - seen.start < Self.patience))
        overview = seen
        // Windows that came to stay are looked at less and less often
        let age = isOpen || isLeaving ? 0 : time - (seen.witnessCameBack ?? seen.start)
        planLook(at: time + max(Self.interval, age))
    }

    private mutating func planLook(at time: Double) { lookAt = min(lookAt ?? time, time) }
}
