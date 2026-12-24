import Testing
@testable import LiveNotchCore

struct SpaceLiftTests {
    /// What macOS 27.2.1 makes when a window goes into fullscreen, in the order it was heard.
    private static let entrance: [(id: UInt64, kind: Int32, level: Int32)] = [
        (1769, 6, 0), (1768, 4, 0), (1770, 5, 0), (1771, 3, 3), (1772, 3, 2),
    ]

    @Test func risesForAnEntranceAndComesBackWhenItIsOver() {
        var lift = SpaceLift()
        #expect(lift.level == 0)
        for space in Self.entrance { lift.appeared(space.id, kind: space.kind, level: space.level) }
        #expect(lift.level == 4)
        lift.vanished(1772)
        #expect(lift.level == 4)
        // The Space of the fullscreen window itself stays for hours, and nobody waits for it
        lift.vanished(1771)
        #expect(lift.level == SpaceLift.rest)
    }

    @Test func isUpFromTheFirstOfThem() {
        var lift = SpaceLift()
        lift.appeared(1, kind: 3, level: 2)
        #expect(lift.level == 3)
        lift.appeared(2, kind: 3, level: 3)
        #expect(lift.level == 4)
        lift.vanished(2)
        #expect(lift.level == 3)
    }

    /// Mission Control over a fullscreen window: one Space at the same level, but above ours because it is newer.
    @Test func risesAboveASpaceOfItsOwnLevel() {
        var lift = SpaceLift()
        lift.appeared(1899, kind: 3, level: 0)
        #expect(lift.level == 1)
        lift.vanished(1899)
        #expect(lift.level == SpaceLift.rest)
    }

    /// A swipe may still be going on then, so nothing of ours moves.
    @Test(arguments: ["fullscreen-mc-entry", "fullscreen-mc-discrete-return", "spaces-bar-zoom", "spaces-bar-interactive-zoom"])
    func anIslandThatHidesInMissionControlLetsItPass(name: String) {
        var lift = SpaceLift()
        lift.hidesInMissionControl = true
        lift.appeared(1899, kind: 3, level: 0, name: "window-manager-dock-layering-" + name)
        #expect(lift.level == SpaceLift.rest)
        #expect(lift.isPassing)
        #expect(lift.isOutranked)
        // A window that goes into fullscreen is another matter
        lift.appeared(1900, kind: 3, level: 2, name: "fullscreen-windows-to-ignore")
        #expect(lift.level == 3)
        lift.vanished(1900)
        #expect(lift.level == SpaceLift.rest)
        lift.vanished(1899)
        #expect(!lift.isPassing)
        #expect(!lift.isOutranked)
    }

    @Test func missionControlDoesNotOutrankAnIslandThatStays() {
        var lift = SpaceLift()
        lift.appeared(1899, kind: 3, level: 0, name: "window-manager-dock-layering-fullscreen-mc-entry")
        #expect(!lift.isOutranked)
        #expect(lift.level == 1)
        // The setting may change in the middle
        lift.hidesInMissionControl = true
        #expect(lift.isOutranked)
        #expect(lift.level == SpaceLift.rest)
    }

    /// Another program, or a macOS that calls it something else.
    @Test func aSpaceWithoutAKnownNameIsOutdoneAsUsual() {
        var lift = SpaceLift()
        lift.hidesInMissionControl = true
        lift.appeared(1899, kind: 3, level: 0, name: "somebody else")
        #expect(!lift.isOutranked)
        #expect(lift.level == 1)
    }

    @Test(arguments: [Int32(100), 300, 400, 600, 800, .max, -1])
    func staysBelowTheLockScreen(level: Int32) {
        var lift = SpaceLift()
        lift.appeared(7, kind: 3, level: level)
        #expect(lift.level == SpaceLift.rest)
        #expect(!lift.isPassing)
    }

    @Test(arguments: [Int32(0), 1, 2, 4, 5, 6])
    func desktopsAndFullscreenWindowsDoNotLiftIt(kind: Int32) {
        var lift = SpaceLift()
        lift.appeared(7, kind: kind, level: 5)
        #expect(lift.level == SpaceLift.rest)
    }

    @Test func givesUpOnASpaceThatStays() {
        var lift = SpaceLift()
        lift.hidesInMissionControl = true
        lift.appeared(1, kind: 3, level: 9)
        lift.appeared(3, kind: 3, level: 0, name: "dock-layering")
        lift.settle()
        #expect(lift.level == SpaceLift.rest)
        #expect(!lift.isPassing)
        #expect(!lift.isOutranked)
        // Its late end must not hurt the next entrance
        lift.appeared(2, kind: 3, level: 2)
        lift.vanished(1)
        #expect(lift.level == 3)
    }

    @Test func isAlwaysAboveWhateverPassesAndNeverHigherThanNeeded() {
        var random = SeededRandom(seed: 27)
        for round in 0..<200 {
            var lift = SpaceLift()
            lift.hidesInMissionControl = round.isMultiple(of: 2)
            var passing: [UInt64: Int32] = [:]
            // The even ones belong to Mission Control
            func isOutdone(_ id: UInt64) -> Bool { !lift.hidesInMissionControl || !id.isMultiple(of: 2) }
            for _ in 0..<40 {
                let id = UInt64.random(in: 1...8, using: &random)
                if Bool.random(using: &random) {
                    let level = Int32.random(in: 0...9, using: &random)
                    lift.appeared(id, kind: 3, level: level, name: id.isMultiple(of: 2) ? "dock-layering" : "")
                    passing[id] = level
                } else {
                    lift.vanished(id)
                    passing[id] = nil
                }
                #expect(lift.level == (passing.filter { isOutdone($0.key) }.values.max() ?? -1) + 1)
                #expect(lift.isPassing == !passing.isEmpty)
                #expect(lift.isOutranked == passing.keys.contains { !isOutdone($0) })
            }
            for id in passing.keys { lift.vanished(id) }
            #expect(!lift.isPassing && !lift.isOutranked)
            #expect(lift.level == SpaceLift.rest)
        }
    }
}
