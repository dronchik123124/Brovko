import CoreGraphics
import Testing
@testable import LiveNotchCore

struct IslandPresentationTests {
    static let frame = 1.0 / 120
    static let closed = IslandLayoutTests.layout([])
    static let open = IslandLayoutTests.layout([.clicked])
    static let volume = IslandLayoutTests.layout([IslandLayoutTests.volume])
    static let playing = IslandLayoutTests.layout([.activityStarted(.nowPlaying)])

    @Test func settlesExactlyOnTheLayout() {
        var island = IslandPresentation(layout: Self.closed)
        #expect(!island.isMoving)
        island.move(to: Self.open, as: .open, motion: Motion())
        #expect(island.isMoving)
        run(&island, seconds: 3)
        #expect(!island.isMoving)
        #expect(island.frame.contour == Self.open.contour)
        #expect(island.frame.card.opacity == 1)
        #expect(island.frame.card.blur == 0)
    }

    @Test func contentWaitsForTheShapeAndLeavesFirst() {
        var island = IslandPresentation(layout: Self.closed)
        island.move(to: Self.open, as: .open, motion: Motion())
        run(&island, seconds: 0.05)
        #expect(island.frame.card.opacity == 0)
        #expect(island.frame.contour.height > 34)
        run(&island, seconds: 2)

        island.move(to: Self.closed, as: .close, motion: Motion())
        run(&island, seconds: 0.035)
        #expect(island.frame.card.opacity < 0.95)
        #expect(island.frame.contour == Self.open.contour)
        run(&island, seconds: 0.1)
        #expect(island.frame.card.opacity < 0.2)
        #expect(island.frame.contour.height > 60)
    }

    @Test func turningAroundStartsFromTheSameFrame() {
        var island = IslandPresentation(layout: Self.closed)
        island.move(to: Self.open, as: .open, motion: Motion())
        run(&island, seconds: 0.12)
        let before = island.frame
        island.move(to: Self.closed, as: .close, motion: Motion())
        #expect(island.frame == before)
        island.advance(by: Self.frame)
        #expect(island.frame.contour.height > before.contour.height)
    }

    @Test func finishingSkipsToTheEndOfADelayedMove() {
        var island = IslandPresentation(layout: Self.open)
        island.move(to: Self.closed, as: .close, motion: Motion())
        island.finish()
        #expect(!island.isMoving)
        #expect(island.frame.contour == Self.closed.contour)
        #expect(island.frame.card.opacity == 0)
    }

    @Test func barStartsFromTheFirstValueAndThenSlides() {
        var island = IslandPresentation(layout: Self.closed)
        island.setLevel(of: Self.bar(.volume, 0.6))
        island.move(to: Self.volume, as: .hudIn, motion: Motion())
        #expect(island.frame.level == 0.6)
        run(&island, seconds: 0.4)
        island.setLevel(of: Self.bar(.volume, 0.7))
        #expect(island.frame.level == 0.6)
        run(&island, seconds: 0.05)
        #expect(island.frame.level > 0.6 && island.frame.level < 0.7)
        run(&island, seconds: 1)
        #expect(island.frame.level == 0.7)
        island.setLevel(of: Self.bar(.brightness, 0.2))
        #expect(island.frame.level == 0.2)
    }

    @Test func barKeepsItsPlaceWhenTheCardOpensUnderIt() {
        var island = IslandPresentation(layout: Self.closed)
        island.setLevel(of: Self.bar(.volume, 0.3))
        island.move(to: Self.volume, as: .hudIn, motion: Motion())
        run(&island, seconds: 0.5)
        island.move(to: IslandLayoutTests.layout([IslandLayoutTests.volume, .clicked]), as: .open, motion: Motion())
        run(&island, seconds: 1)
        #expect(island.frame.overlay.opacity == 0)
        #expect(island.frame.row.opacity == 1)
        island.setLevel(of: Self.bar(.volume, 0.4))
        #expect(island.frame.level == 0.3)
    }

    @Test func aMutedBarIsEmpty() {
        var island = IslandPresentation(layout: Self.closed)
        island.setLevel(of: .hud(HUD(kind: .volume, level: 0.8, isMuted: true)))
        #expect(island.frame.level == 0)
    }

    @Test func barDoesNotGrowOutOfANotice() {
        var island = IslandPresentation(layout: Self.closed)
        island.setLevel(of: Self.bar(.volume, 0.3))
        island.setLevel(of: .alert(.battery))
        island.move(to: Self.volume, as: .hudIn, motion: Motion())
        run(&island, seconds: 0.5)
        island.setLevel(of: Self.bar(.volume, 0.8))
        #expect(island.frame.level == 0.8)
    }

    private static func bar(_ kind: HUD.Kind, _ level: Double) -> Overlay { .hud(HUD(kind: kind, level: level)) }

    @Test(arguments: MotionPreset.allCases)
    func aHundredInterruptionsNeverJump(preset: MotionPreset) {
        var random = SeededRandom(seed: 5)
        let motion = Motion(MotionSettings(preset: preset))
        let places: [(IslandLayout, Motion.Move)] = [
            (Self.closed, .close), (Self.open, .open), (Self.volume, .hudIn), (Self.playing, .hudOut), (Self.closed, .leave),
        ]
        var island = IslandPresentation(layout: Self.closed)
        var speeds: [CGFloat] = []
        for _ in 0..<100 {
            switch Int.random(in: 0..<6, using: &random) {
            case 0: island.pull(.down, by: .random(in: 0...60, using: &random))
            case 1: island.push(.upper)
            default:
                let place = places.randomElement(using: &random)!
                island.move(to: place.0, as: place.1, motion: motion)
            }
            for _ in 0..<Int.random(in: 1...18, using: &random) {
                let before = island.frame.contour
                island.advance(by: Self.frame)
                let after = island.frame.contour
                speeds.append(after.bottom - before.bottom)
                #expect(abs(after.bottom - before.bottom) < 16)
                #expect(abs(after.width - before.width) < 24)
                // A lively spring may dip a little under the resting size, which the hardware notch hides
                #expect(after.width > 150)
                #expect(after.bottom > 20)
            }
        }
        let kinks = zip(speeds, speeds.dropFirst()).map { abs($1 - $0) }
        #expect(kinks.max()! < 6)
    }

    @Test func eachPressAtTheLimitAddsLess() {
        var island = IslandPresentation(layout: Self.volume)
        var gains: [CGFloat] = []
        for _ in 0..<6 {
            let before = island.frame.contour.right
            island.push(.upper)
            run(&island, seconds: 0.05)
            gains.append(island.frame.contour.right - before)
        }
        #expect(gains[0] > 5)
        #expect(gains[1] < gains[0])
        #expect(island.frame.contour.right < Self.volume.contour.right + Motion.pushLimit * 1.5)
        #expect(island.frame.contour.left == Self.volume.contour.left)
        run(&island, seconds: 4)
        #expect(island.frame.contour == Self.volume.contour)
    }

    @Test func lowerLimitPushesTheOtherSide() {
        var island = IslandPresentation(layout: Self.volume)
        island.push(.lower)
        run(&island, seconds: 0.05)
        #expect(island.frame.contour.left < Self.volume.contour.left - 5)
        #expect(island.frame.contour.right == Self.volume.contour.right)
        #expect(abs(island.frame.stretch - (island.frame.contour.left - Self.volume.contour.left)) < 1e-9)
    }

    @Test func releasedShapeReturns() {
        var island = IslandPresentation(layout: Self.closed)
        island.pull(.down, by: 30)
        run(&island, seconds: 0.2)
        #expect(island.frame.contour.height > 40)
        island.release()
        run(&island, seconds: 3)
        #expect(island.frame.contour == Self.closed.contour)
    }

    /// Reduce Motion may come while the closed island calls, and no change of the shape is needed for it.
    @Test func reducedMotionCalmsTheVeryNextPulse() {
        var island = IslandPresentation(layout: Self.playing)
        island.pulse()
        run(&island, seconds: 0.05)
        #expect(island.frame.contour.width > Self.playing.contour.width + 5)
        run(&island, seconds: 3)

        island.motion = Motion(reduceMotion: true)
        island.pulse()
        island.push(.upper)
        run(&island, seconds: 0.05)
        #expect(island.frame.contour == Self.playing.contour)
    }

    private func run(_ island: inout IslandPresentation, seconds: Double) {
        for _ in 0..<Int((seconds / Self.frame).rounded()) { island.advance(by: Self.frame) }
    }
}
