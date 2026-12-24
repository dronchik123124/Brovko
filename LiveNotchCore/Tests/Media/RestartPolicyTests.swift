import Testing
@testable import LiveNotchCore

struct RestartPolicyTests {
    var policy = RestartPolicy()

    @Test mutating func thePauseGrowsAndThenItGivesUp() {
        let decisions = (0..<6).map { _ in policy.ended(after: 0.1) }
        #expect(decisions == [1, 2, 4, 8, 16].map { .restart(after: $0) } + [.giveUp])
        #expect(policy.ended(after: 0.1) == .giveUp)
    }

    @Test mutating func aLongLifeForgivesEverything() {
        for _ in 0..<6 { _ = policy.ended(after: 0.1) }
        #expect(policy.ended(after: 3600) == .restart(after: 1))
        #expect(policy.ended(after: 0.1) == .restart(after: 2))
    }
}
