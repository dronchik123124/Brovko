import CoreGraphics
import Testing
@testable import LiveNotchCore

struct NotchGeometryTests {
    static let builtIn = ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        topInset: 32,
        leftOfNotch: CGRect(x: 0, y: 950, width: 663.5, height: 32),
        rightOfNotch: CGRect(x: 848.5, y: 950, width: 663.5, height: 32),
        menuBarHeight: 33
    )
    static let external = ScreenMetrics(frame: CGRect(x: 1512, y: -98, width: 1920, height: 1080), scale: 1)

    @Test func restShapeMatchesTheHardwareNotch() {
        let geometry = NotchGeometry(screen: Self.builtIn)
        #expect(geometry.style == .notch)
        #expect(geometry.restSize == CGSize(width: 185, height: 32))
        #expect(geometry.anchor == CGPoint(x: 756, y: 982))
        #expect(geometry.gap == 0)
    }

    @Test func islandStaysInTheMiddleWhenTheReportedGapIsShifted() {
        var screen = Self.builtIn
        screen.leftOfNotch?.size.width = 665
        screen.rightOfNotch?.origin.x = 850
        let geometry = NotchGeometry(screen: screen)
        #expect(geometry.anchor.x == 756)
        #expect(geometry.restSize.width == 185)
    }

    @Test func tuningIsAddedAndCannotMakeTheNotchVanish() {
        let wider = NotchGeometry(screen: Self.builtIn, tuning: NotchTuning(width: 6, height: -2))
        #expect(wider.restSize == CGSize(width: 191, height: 30))
        let absurd = NotchGeometry(screen: Self.builtIn, tuning: NotchTuning(width: -900, height: -900))
        #expect(absurd.restSize.width > 0)
        #expect(absurd.restSize.height > 0)
    }

    @Test func screenWithoutANotchGetsACapsule() {
        let geometry = NotchGeometry(screen: Self.external)
        #expect(geometry.style == .capsule)
        #expect(geometry.gap > 0)
        #expect(geometry.anchor == CGPoint(x: 2472, y: 982))
    }

    @Test func drawnNotchIsAsTallAsTheMenuBar() {
        var screen = Self.external
        screen.menuBarHeight = 30
        let geometry = NotchGeometry(screen: screen, forceDrawnNotch: true)
        #expect(geometry.style == .drawnNotch)
        #expect(geometry.restSize.height == 30)
        #expect(geometry.gap == 0)
    }

    @Test func forcingANotchChangesNothingWhereOneExists() {
        #expect(NotchGeometry(screen: Self.builtIn, forceDrawnNotch: true) == NotchGeometry(screen: Self.builtIn))
    }

    /// Numbers other developers measured on a Mac17,13.
    static let systemIsland = ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 993),
        topInset: 40,
        leftOfNotch: CGRect(x: 0, y: 953, width: 726.5, height: 40),
        rightOfNotch: CGRect(x: 785.5, y: 953, width: 726.5, height: 40),
        menuBarHeight: 40
    )

    @Test func screenWithASystemIslandGetsACapsuleBelowTheCamera() {
        #expect(Self.systemIsland.hasSystemIsland)
        #expect(!Self.builtIn.hasSystemIsland)
        #expect(!Self.external.hasSystemIsland)
        let geometry = NotchGeometry(screen: Self.systemIsland, forceDrawnNotch: true)
        #expect(geometry.style == .capsule)
        #expect(geometry.gap > 40)
    }

    @Test func windowTouchesTheTopEdgeOnWholePixels() {
        var screen = Self.external
        screen.frame.size.width = 1921
        let geometry = NotchGeometry(screen: screen)
        let frame = geometry.windowFrame(canvas: CGSize(width: 640, height: 340))
        #expect(frame.maxY == screen.frame.maxY)
        #expect(frame.minX == frame.minX.rounded())
        #expect(abs(frame.midX - geometry.anchor.x) <= 0.5)
    }

    @Test func windowReachesOverTheTopEdgeUnlessADisplayIsThere() {
        var screen = Self.builtIn
        #expect(NotchGeometry(screen: screen).windowFrame(canvas: IslandLayout.canvas).maxY == 984)
        screen.hasScreenAbove = true
        #expect(NotchGeometry(screen: screen).windowFrame(canvas: IslandLayout.canvas).maxY == 982)
        #expect(NotchGeometry(screen: Self.external).windowFrame(canvas: IslandLayout.canvas).maxY == Self.external.frame.maxY)
    }

    @Test(arguments: [0.0, 1, 3], [CGFloat(1), 2])
    func sidesOfADrawnShapeFallOnWholePixels(correction: Double, scale: CGFloat) {
        var screen = Self.external
        screen.scale = scale
        for isForced in [true, false] {
            let geometry = NotchGeometry(screen: screen, tuning: NotchTuning(width: correction), forceDrawnNotch: isForced)
            let side = geometry.restSize.width / 2 * scale
            #expect(side == side.rounded())
        }
    }
}
