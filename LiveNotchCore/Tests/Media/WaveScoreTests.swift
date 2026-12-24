import Testing
@testable import LiveNotchCore

struct WaveScoreTests {
    @Test func theTuneIsLongAndItsEndMeetsTheStart() {
        #expect(WaveScore.duration > 30)
        #expect(WaveScore.levels.count == WaveScore.barCount)
        for row in WaveScore.levels {
            #expect(row.first == row.last)
            #expect(row.allSatisfy { (0...1).contains($0) })
            #expect(Double(row.count - 1) * WaveScore.stepDuration == WaveScore.duration)
        }
    }

    @Test func theBarsDoNotMoveAsOne() {
        let levels = WaveScore.levels
        for bar in 1..<levels.count { #expect(levels[bar] != levels[0]) }
        #expect(levels.allSatisfy { ($0.max() ?? 0) > 0.6 && ($0.min() ?? 1) < 0.3 })
    }

    @Test func aLevelBetweenTwoStepsLiesBetweenThem() {
        let row = WaveScore.levels[1], middle = WaveScore.level(of: 1, at: 10.5 * WaveScore.stepDuration)
        #expect((min(row[10], row[11])...max(row[10], row[11])).contains(middle))
        #expect(abs(WaveScore.level(of: 1, at: WaveScore.duration * 3) - row[0]) < 1e-6)
    }
}
