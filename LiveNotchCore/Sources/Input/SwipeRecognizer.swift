import Foundation

/// Turns a stream of two finger scroll events into one clear swipe.
///
/// One touch gives at most one action. The rest of the touch and the momentum that follows
/// it are ignored, otherwise a single flick would skip three tracks.
public struct SwipeRecognizer: Sendable {
    public enum Phase: Sendable {
        case began
        case changed
        case ended
        case cancelled
        case momentum
    }

    /// Movement of the fingers since the last event: right and down are positive.
    public struct Sample: Sendable {
        public var phase: Phase
        public var dx: Double
        public var dy: Double
        public var time: Double

        public init(phase: Phase, dx: Double = 0, dy: Double = 0, time: Double) {
            self.phase = phase
            self.dx = dx
            self.dy = dy
            self.time = time
        }
    }

    public enum Output: Equatable, Sendable {
        case ignored
        /// The fingers are still down and the shape should follow them.
        case dragging(SwipeDirection, distance: Double)
        case swiped(SwipeDirection)
        case released
    }

    static let axisLock = 5.0
    static let triggerDistance = 42.0
    static let flickDistance = 12.0
    static let flickSpeed = 500.0
    private static let speedWindow = 0.08
    /// A very short flick can end within one or two events, and dividing by almost nothing would make anything fast.
    private static let shortestSpan = 1.0 / 60

    private struct Step: Sendable {
        var start: Double
        var end: Double
        var dx: Double
        var dy: Double
    }

    private enum Axis: Sendable {
        case horizontal
        case vertical
    }

    private var axis: Axis?
    private var x = 0.0
    private var y = 0.0
    private var isTracking = false
    private var isDragging = false
    private var recent: [Step] = []

    public init() {}

    public mutating func handle(_ sample: Sample, accepts: (SwipeDirection) -> Bool) -> Output {
        switch sample.phase {
        case .began:
            self = SwipeRecognizer()
            isTracking = true
            return move(sample, accepts: accepts)
        case .changed:
            return isTracking ? move(sample, accepts: accepts) : .ignored
        case .ended:
            guard isTracking else { return .ignored }
            return finish(at: sample.time, accepts: accepts)
        case .cancelled:
            defer { self = SwipeRecognizer() }
            return isDragging ? .released : .ignored
        case .momentum:
            return .ignored
        }
    }

    private mutating func move(_ sample: Sample, accepts: (SwipeDirection) -> Bool) -> Output {
        x += sample.dx
        y += sample.dy
        // Fingers that rested for a while and then moved did not spend that while on the move
        let start = recent.last.map { max($0.end, sample.time - Self.shortestSpan) } ?? sample.time - Self.shortestSpan / 2
        recent.append(Step(start: start, end: sample.time, dx: sample.dx, dy: sample.dy))
        recent.removeAll { sample.time - $0.end > Self.speedWindow }
        if axis == nil, max(abs(x), abs(y)) >= Self.axisLock {
            axis = abs(x) > abs(y) ? .horizontal : .vertical
        }
        guard let axis else { return .ignored }

        let (direction, distance) = travel(along: axis)
        guard accepts(direction) else {
            guard isDragging else { return .ignored }
            isDragging = false
            return .released
        }
        if distance >= Self.triggerDistance {
            self = SwipeRecognizer()
            return .swiped(direction)
        }
        isDragging = true
        return .dragging(direction, distance: distance)
    }

    private mutating func finish(at time: Double, accepts: (SwipeDirection) -> Bool) -> Output {
        defer { self = SwipeRecognizer() }
        guard let axis, isDragging else { return .ignored }
        let (direction, distance) = travel(along: axis)
        let sign = direction == .down || direction == .right ? 1.0 : -1.0
        if distance >= Self.flickDistance, sign * speed(along: axis, at: time) >= Self.flickSpeed, accepts(direction) {
            return .swiped(direction)
        }
        return .released
    }

    private func speed(along axis: Axis, at time: Double) -> Double {
        // A touch often starts with an empty event, and the wait for the first real one is not a part of the movement
        let steps = recent.filter { time - $0.end <= Self.speedWindow }.drop { $0.dx == 0 && $0.dy == 0 }
        guard let first = steps.first else { return 0 }
        let distance = steps.reduce(0) { $0 + (axis == .horizontal ? $1.dx : $1.dy) }
        return distance / max(time - first.start, Self.shortestSpan)
    }

    private func travel(along axis: Axis) -> (SwipeDirection, Double) {
        switch axis {
        case .horizontal: (x > 0 ? .right : .left, abs(x))
        case .vertical: (y > 0 ? .down : .up, abs(y))
        }
    }
}

/// Decides whose a touch is: a list under it keeps it when it has somewhere to scroll, the rest are swipes.
///
/// The answer holds until the next touch, the momentum included. A list that comes to its end does not close
/// the card, and the rest of a swipe does not scroll a list, not even one that has only just appeared.
public struct TouchRouter: Sendable {
    public enum Owner: Sendable {
        case list
        case island
    }

    private var owner: Owner?
    private var x = 0.0
    private var y = 0.0

    public init(hasList: Bool) {
        owner = hasList ? nil : .island
    }

    /// - Parameters:
    ///   - isLast: the fingers are up again.
    ///   - canScroll: gets the movement down, so above zero it is about what lies above.
    /// - Returns: nothing until the direction is clear.
    public mutating func move(dx: Double, dy: Double, isLast: Bool = false, canScroll: (Double) -> Bool) -> Owner? {
        guard owner == nil else { return owner }
        x += dx
        y += dy
        if max(abs(x), abs(y)) >= SwipeRecognizer.axisLock {
            owner = abs(y) >= abs(x) && canScroll(y) ? .list : .island
        } else if isLast {
            owner = .list
        }
        return owner
    }
}

/// The further you pull, the less it gives, and it never goes past the limit.
public func rubberBand(_ distance: Double, limit: Double) -> Double {
    guard limit > 0 else { return 0 }
    let pull = abs(distance) * 0.55 / limit
    return (distance < 0 ? -1 : 1) * limit * pull / (pull + 1)
}
