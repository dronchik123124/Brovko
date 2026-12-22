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

    private enum Axis: Sendable {
        case horizontal
        case vertical
    }

    private var axis: Axis?
    private var x = 0.0
    private var y = 0.0
    private var isTracking = false
    private var isDragging = false
    private var recent: [(time: Double, distance: Double)] = []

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
        if axis == nil, max(abs(x), abs(y)) >= Self.axisLock {
            axis = abs(x) > abs(y) ? .horizontal : .vertical
        }
        guard let axis else { return .ignored }

        recent.append((sample.time, axis == .horizontal ? sample.dx : sample.dy))
        recent.removeAll { sample.time - $0.time > Self.speedWindow }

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
        recent.removeAll { time - $0.time > Self.speedWindow }
        let sign = direction == .down || direction == .right ? 1.0 : -1.0
        let speed = sign * recent.reduce(0) { $0 + $1.distance } / Self.speedWindow
        if distance >= Self.flickDistance, speed >= Self.flickSpeed, accepts(direction) {
            return .swiped(direction)
        }
        return .released
    }

    private func travel(along axis: Axis) -> (SwipeDirection, Double) {
        switch axis {
        case .horizontal: (x > 0 ? .right : .left, abs(x))
        case .vertical: (y > 0 ? .down : .up, abs(y))
        }
    }
}

/// The further you pull, the less it gives, and it never goes past the limit.
public func rubberBand(_ distance: Double, limit: Double) -> Double {
    guard limit > 0 else { return 0 }
    let pull = abs(distance) * 0.55 / limit
    return (distance < 0 ? -1 : 1) * limit * pull / (pull + 1)
}
