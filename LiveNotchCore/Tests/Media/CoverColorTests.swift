import Testing
@testable import LiveNotchCore

struct CoverColorTests {
    private func cover(_ parts: [(red: UInt8, green: UInt8, blue: UInt8, count: Int)]) -> [UInt8] {
        parts.flatMap { part in (0..<part.count).flatMap { _ in [part.red, part.green, part.blue, 255] } }
    }

    private func light(_ color: BarColor) -> Double { 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue }

    @Test func aSmallVividSpotWinsOverALargeDarkBackground() {
        let color = CoverColor.pick(from: cover([(20, 22, 30, 500), (240, 60, 40, 76)]))
        #expect(color.red == 1)
        #expect(color.red > color.green + 0.3)
    }

    @Test func aDarkBlueCoverStillGivesAVisibleColor() {
        let color = CoverColor.pick(from: cover([(10, 20, 90, 576)]))
        #expect(color.blue == 1)
        #expect(light(color) > 0.4)
        #expect(color.red < 0.6)
    }

    @Test(arguments: [(UInt8(0), 0), (128, 128), (255, 255)])
    func aCoverWithoutColorGivesALightGray(level: (UInt8, Int)) {
        let color = CoverColor.pick(from: cover([(level.0, level.0, level.0, 576)]))
        #expect(abs(color.red - color.blue) < 0.05)
        #expect(light(color) > 0.8)
    }

    @Test func nothingToLookAtDoesNoHarm() {
        #expect(CoverColor.pick(from: []) == CoverColor.pick(from: [1, 2]))
    }
}
