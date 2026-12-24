import CoreGraphics
import Testing
@testable import LiveNotchCore

struct PointerRegionTests {
    static let closed = IslandLayoutTests.layout([])
    static let open = IslandLayoutTests.layout([.clicked])

    @Test func leavingNeedsAFewMorePointsThanEntering() {
        let region = PointerRegion(drawn: Self.closed.contour, layout: Self.closed)
        let justOutside = CGPoint(x: 95, y: 10)
        #expect(!region.contains(justOutside, wasInside: false))
        #expect(region.contains(justOutside, wasInside: true))
        #expect(!region.contains(CGPoint(x: 99, y: 10), wasInside: true))
    }

    @Test func fastPointerInsideTheFutureCardStillCounts() {
        let region = PointerRegion(drawn: Self.closed.contour, layout: Self.open)
        #expect(region.contains(CGPoint(x: 60, y: 90), wasInside: true))
        #expect(!region.contains(CGPoint(x: 60, y: 190), wasInside: true))
    }

    @Test func closingCardCountsOnlyWhereItIsStillDrawn() {
        let region = PointerRegion(drawn: Self.open.contour, layout: Self.closed)
        #expect(region.contains(CGPoint(x: 60, y: 90), wasInside: false))
    }

    @Test func pointerFarFromEverythingIsFar() {
        let region = PointerRegion(drawn: Self.closed.contour, layout: Self.open)
        #expect(!region.isFar(CGPoint(x: 0, y: 150)))
        #expect(region.isFar(CGPoint(x: 0, y: 400)))
        #expect(region.isFar(CGPoint(x: -500, y: 5)))
    }

    @Test func topEdgeStandsInForAHiddenCapsule() {
        let hidden = IslandLayoutTests.layout([], on: IslandLayoutTests.capsule)
        let region = PointerRegion(drawn: hidden.contour, layout: hidden)
        #expect(region.contains(CGPoint(x: 20, y: 0), wasInside: false))
        #expect(!region.contains(CGPoint(x: 20, y: 8), wasInside: false))
        #expect(!region.contains(CGPoint(x: 200, y: 0), wasInside: false))
    }
}
