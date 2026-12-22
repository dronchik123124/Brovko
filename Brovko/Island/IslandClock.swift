import Foundation
import Observation

/// The pace of everything that moves or waits. The debug panel slows it down to look at a motion closely.
@MainActor
@Observable
final class IslandClock {
    static let shared = IslandClock()

    var slowdown = 1.0

    func wait(_ seconds: Double) async throws {
        try await Task.sleep(for: .seconds(seconds * slowdown))
    }
}
