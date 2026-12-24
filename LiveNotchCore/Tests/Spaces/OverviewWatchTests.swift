import Testing
@testable import LiveNotchCore

struct OverviewWatchTests {
    /// Plays what macOS does against the watch, and looks when the watch asks for it, as the app does.
    /// The times of the first tests were measured on macOS 27.2.1, the hint is at zero.
    private struct Rehearsal {
        var hints: [Double] = [0]
        var windows: [Range<Double>] = []
        /// When the witness is out of sight.
        var hidden: [Range<Double>] = []

        struct Outcome {
            var hides: [Double] = []
            var returns: [Double] = []
            var looks: [Double] = []
            var watch: OverviewWatch
        }

        func run(until end: Double = 10) -> Outcome {
            var out = Outcome(watch: OverviewWatch(isWitnessHidden: hidden.contains { $0.contains(-1) }))
            var events = hints.map { (time: $0, isHidden: Bool?.none) }
            events += hidden.flatMap { [(time: $0.lowerBound, isHidden: true), (time: $0.upperBound, isHidden: false)] }
            events.sort { $0.time < $1.time }
            while true {
                let wasOpen = out.watch.isOpen
                let next = events.first?.time ?? .infinity, look = out.watch.lookAt ?? .infinity
                let time = min(next, look)
                guard time < end else { return out }
                if look <= next {
                    out.looks.append(look)
                    out.watch.look(finds: windows.contains { $0.contains(look) }, at: look)
                } else if let isHidden = events.removeFirst().isHidden {
                    out.watch.witness(isHidden: isHidden, at: time)
                } else {
                    out.watch.hint(at: time)
                }
                if out.watch.isOpen, !wasOpen { out.hides.append(time) }
                if !out.watch.isOpen, wasOpen { out.returns.append(time) }
            }
        }
    }

    @Test func missionControlOverTheDesktop() {
        let out = Rehearsal(hints: [0, 1.366], windows: [0.009..<1.779], hidden: [0.299..<1.376]).run()
        #expect(out.hides == [0.01])
        // Back with the windows, and not half a second later when macOS has put everything away
        #expect(out.returns == [1.376])
        #expect(out.watch.lookAt == nil)
    }

    @Test func missionControlOverAFullscreenWindow() throws {
        let out = Rehearsal(hints: [0, 1.908], windows: [0.02..<1.927], hidden: [0.57..<1.927]).run()
        #expect(out.hides.count == 1)
        #expect(try #require(out.hides.first) < 0.05)
        #expect(out.returns == [1.927])
        #expect(out.watch.lookAt == nil)
    }

    @Test func theWindowsOfOneApp() {
        let out = Rehearsal(hints: [0, 0.004, 1.376], windows: [0.015..<1.691], hidden: [0.306..<1.392]).run()
        #expect(out.hides.count == 1)
        #expect(out.returns == [1.392])
    }

    /// The witness is out of sight then, and macOS sends hints as well.
    @Test func slidingDesktopsNeverHideTheIsland() {
        let out = Rehearsal(hints: [0, 0.01, 0.02, 0.9], windows: [], hidden: [0.1..<0.37, 1.2..<1.5]).run()
        #expect(out.hides.isEmpty)
        #expect(out.watch.lookAt == nil)
    }

    @Test func aBusyMacShowsTheWindowsLater() {
        for delay in [0.05, 0.1, 0.2, 0.39] {
            let out = Rehearsal(windows: [delay..<3], hidden: [delay + 0.3..<2.6]).run()
            #expect(out.hides.count == 1)
            #expect(out.returns == [2.6])
        }
    }

    @Test func closedBeforeTheWitnessNoticed() throws {
        let out = Rehearsal(hints: [0, 0.2], windows: [0.009..<0.5]).run()
        #expect(out.hides == [0.01])
        #expect(out.returns.count == 1)
        #expect(try #require(out.returns.first) < 0.72)
        #expect(out.watch.lookAt == nil)
    }

    /// On a system that gives no hints at all, the witness is the only one to tell.
    @Test func theWitnessIsAHintToo() throws {
        let out = Rehearsal(hints: [], windows: [0..<2], hidden: [0.3..<1.6]).run()
        #expect(out.hides.count == 1)
        #expect(try #require(out.hides.first) < 0.32)
        #expect(out.returns == [1.6])
    }

    @Test func aDesktopThatSlidesInAfterwardsDoesNotMakeItBlink() {
        let out = Rehearsal(hints: [0, 1.4, 1.5], windows: [0.009..<1.95], hidden: [0.3..<1.41, 1.5..<1.8]).run()
        #expect(out.hides.count == 1)
        #expect(out.returns == [1.41])
    }

    @Test func openedAgainWhileItWasClosing() throws {
        let out = Rehearsal(hints: [0, 1.4, 1.6], windows: [0.009..<6], hidden: [0.3..<1.41, 1.9..<5.6]).run()
        #expect(out.hides.count == 2)
        #expect(try #require(out.hides.last) < 1.41 + OverviewWatch.farewell + OverviewWatch.interval + 0.01)
        #expect(out.returns == [1.41, 5.6])
    }

    @Test func theNextTimeIsLikeTheFirst() throws {
        let out = Rehearsal(hints: [0, 1.4, 5, 6.4], windows: [0.009..<1.8, 5.009..<6.8], hidden: [0.3..<1.41, 5.3..<6.41]).run()
        #expect(out.hides.count == 2)
        #expect(try #require(out.hides.last) < 5.02)
        #expect(out.returns == [1.41, 6.41])
    }

    /// Opened and closed in a moment, and the windows are slow to leave.
    @Test func windowsThatOutstayTheWitnessDoNotHideItAgain() {
        let out = Rehearsal(windows: [0.009..<9], hidden: [0.3..<0.4]).run(until: 20)
        #expect(out.hides == [0.01])
        #expect(out.returns == [0.4])
        #expect(out.watch.lookAt == nil)
    }

    /// On a very busy Mac. What was seen then must not stand in the way of the next time.
    @Test func windowsThatLeaveLateAreForgotten() throws {
        let out = Rehearsal(hints: [0, 70], windows: [0.009..<62.5, 70.009..<73], hidden: [0.3..<60, 70.3..<72.6]).run(until: 90)
        #expect(out.hides.count == 2)
        #expect(try #require(out.hides.last) < 70.02)
        #expect(out.returns == [60, 72.6])
        #expect(out.watch.lookAt == nil)
    }

    @Test func aWitnessWhoIsSeenForAMomentDoesNotEndIt() throws {
        let out = Rehearsal(hints: [0, 5], windows: [0.009..<5.4], hidden: [0.3..<2, 2.05..<5.01]).run()
        #expect(out.hides.count == 2)
        #expect(try #require(out.hides.last) < 3.02)
        #expect(out.returns == [2, 5.01])
    }

    /// Some future macOS may keep such windows on screen for good. The island must not disappear because of that.
    @Test func windowsThatNeverLeaveAreNotBelieved() throws {
        let out = Rehearsal(hints: [0, 4, 8], windows: [0..<100]).run(until: 60)
        #expect(out.hides == [0.01])
        #expect(out.returns.count == 1)
        #expect(try #require(out.returns.first) < OverviewWatch.patience + OverviewWatch.interval + 0.02)
        #expect(out.looks.count < 20)
    }

    /// Something else covers the witness all the time, so only the windows are left to go by.
    @Test func aWitnessWhoSeesNothing() throws {
        let out = Rehearsal(windows: [0.009..<3], hidden: [-2..<100]).run(until: 60)
        #expect(out.hides == [0.01])
        #expect(out.returns.count == 1)
        #expect(try #require(out.returns.first) < 3 + OverviewWatch.interval + 0.01)
        #expect(out.watch.lookAt == nil)
    }

    @Test func aRepeatedWordOfTheWitnessChangesNothing() {
        var watch = OverviewWatch(isWitnessHidden: false)
        watch.hint(at: 0)
        watch.look(finds: true, at: 0.01)
        let before = watch
        watch.witness(isHidden: false, at: 0.1)
        #expect(watch == before)
        #expect(watch.isOpen)
    }

    @Test func hintsOneAfterAnotherDoNotPutOffTheLook() {
        let out = Rehearsal(hints: (0..<100).map { Double($0) * 0.005 }, windows: [0.009..<1], hidden: [0.3..<0.7]).run()
        #expect(out.hides == [0.01])
    }

    @Test func staysHiddenForAsLongAsItIsOpen() {
        let out = Rehearsal(hints: [0, 30, 60], windows: [0.009..<100], hidden: [0.3..<99.6]).run(until: 200)
        #expect(out.hides == [0.01])
        #expect(out.returns == [99.6])
        #expect(out.looks.count < 520)
    }

    @Test func nothingLeavesTheIslandHiddenForever() {
        var random = SeededRandom(seed: 27), hides = 0
        for _ in 0..<2000 {
            func ranges(_ count: Int) -> [Range<Double>] {
                var time = 0.0
                return (0..<Int.random(in: 0...count, using: &random)).map { _ in
                    let start = time + .random(in: 0.01...1.5, using: &random)
                    time = start + .random(in: 0.01...3, using: &random)
                    return start..<time
                }
            }
            let hints = (0..<Int.random(in: 0...8, using: &random)).map { _ in Double.random(in: 0...12, using: &random) }
            let rehearsal = Rehearsal(hints: hints, windows: ranges(4), hidden: ranges(4))
            let out = rehearsal.run(until: 60)
            #expect(!out.watch.isOpen)
            #expect(out.watch.lookAt == nil)
            #expect(out.hides.count == out.returns.count)
            hides += out.hides.count
            for (hide, back) in zip(out.hides, out.returns) {
                // It hides only when the windows are there, and does not stay hidden without them
                #expect(rehearsal.windows.contains { $0.contains(hide) })
                let gone = rehearsal.windows.last { $0.lowerBound <= back }?.upperBound ?? 0
                #expect(back <= gone + OverviewWatch.interval + 0.01)
            }
        }
        #expect(hides > 1000)
    }
}
