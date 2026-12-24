import Foundation

/// One animated number. A new move always starts from the current value and velocity,
/// which is what lets the island turn around in the middle of a motion without a jump.
public struct SpringValue: Equatable, Sendable {
    public private(set) var value: Double
    public private(set) var velocity: Double
    public private(set) var target: Double
    public private(set) var spring: SpringCurve

    private struct Queued: Equatable, Sendable {
        var target: Double
        var spring: SpringCurve
        var delay: Double
    }

    private var queued: Queued?

    public init(_ value: Double, spring: SpringCurve = SpringCurve(duration: 0.4, bounce: 0)) {
        self.value = value
        self.velocity = 0
        self.target = value
        self.spring = spring
    }

    /// Where the value is heading, counting a move that has not started yet.
    public var destination: Double { queued?.target ?? target }

    /// During the delay the previous move goes on, so waiting never freezes the shape.
    public mutating func animate(to newTarget: Double, with newSpring: SpringCurve, after delay: Double = 0) {
        guard delay > 0 else {
            queued = nil
            target = newTarget
            spring = newSpring
            return
        }
        queued = Queued(target: newTarget, spring: newSpring, delay: delay)
    }

    public mutating func push(velocity extra: Double) {
        velocity += extra
    }

    public mutating func snap(to newValue: Double) {
        value = newValue
        target = newValue
        velocity = 0
        queued = nil
    }

    public mutating func advance(by time: Double) {
        var remaining = time
        if var next = queued {
            let wait = min(next.delay, remaining)
            step(by: wait)
            remaining -= wait
            next.delay -= wait
            if next.delay <= 0 {
                target = next.target
                spring = next.spring
                queued = nil
            } else {
                queued = next
            }
        }
        step(by: remaining)
    }

    public func isSettled(within tolerance: Double) -> Bool {
        queued == nil && abs(value - target) <= tolerance && abs(velocity) <= tolerance * 10
    }

    private mutating func step(by time: Double) {
        (value, velocity) = spring.advance(value: value, velocity: velocity, target: target, by: time)
    }
}
