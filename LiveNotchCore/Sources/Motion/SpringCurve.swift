import Foundation

/// A spring described the way SwiftUI does it: how long the move feels and how much it bounces.
///
/// `advance` uses the exact solution of the damped oscillator, so the path does not depend
/// on the frame rate and a dropped frame never changes where the motion ends up.
public struct SpringCurve: Equatable, Sendable {
    public var duration: Double
    public var bounce: Double

    public init(duration: Double, bounce: Double) {
        self.duration = max(duration, 0.01)
        self.bounce = min(max(bounce, 0), 0.99)
    }

    var frequency: Double { 2 * .pi / duration }
    var dampingRatio: Double { 1 - bounce }

    public func advance(value: Double, velocity: Double, target: Double, by time: Double) -> (value: Double, velocity: Double) {
        guard time > 0 else { return (value, velocity) }
        let w = frequency
        let z = dampingRatio
        let x = value - target
        let v = velocity

        // Without any bounce the general formula would divide by zero
        if 1 - z < 1e-4 {
            let decay = exp(-w * time)
            let slope = v + w * x
            return (target + decay * (x + slope * time), decay * (v - slope * w * time))
        }
        let damped = w * (1 - z * z).squareRoot()
        let decay = exp(-z * w * time)
        let c = cos(damped * time)
        let s = sin(damped * time)
        return (
            target + decay * (x * c + (v + z * w * x) / damped * s),
            decay * (v * c - (z * w * v + w * w * x) / damped * s)
        )
    }
}
