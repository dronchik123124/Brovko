import CoreGraphics
import Testing
@testable import BrovkoCore

struct IslandLayoutTests {
    static let notch = NotchGeometry(screen: NotchGeometryTests.builtIn)
    static let capsule = NotchGeometry(screen: NotchGeometryTests.external)
    static let volume = IslandEvent.overlay(.hud(HUD(kind: .volume, level: 0.4)), seconds: 1)

    static let situations: [[IslandEvent]] = [
        [], [.pointerEntered], [.activityStarted(.nowPlaying)], [.activityStarted(.nowPlaying), .pointerEntered],
        [volume], [.overlay(.peek, seconds: 1)], [.clicked], [.activityStarted(.agentSessions), .clicked],
        [.activityStarted(.agentSessions), .clicked, volume],
    ]

    static func state(_ events: [IslandEvent]) -> IslandState {
        var state = IslandState()
        for event in events { _ = state.handle(event, rules: IslandRules()) }
        return state
    }

    static func layout(_ events: [IslandEvent], on geometry: NotchGeometry = notch) -> IslandLayout {
        IslandLayout(state: state(events), geometry: geometry)
    }

    @Test func restingIslandIsExactlyTheNotch() {
        let layout = Self.layout([])
        #expect(layout.contour.body == CGRect(x: -92.5, y: 0, width: 185, height: 32))
        #expect(layout.contour.topRadius < 5)
        #expect(layout.contour.bottomRadius > 10.25)
        #expect(layout.lift == 0)
        #expect(layout.content == .none)
    }

    @Test(arguments: situations)
    func islandGrowsEquallyToBothSidesAndCoversTheNotch(events: [IslandEvent]) {
        let layout = Self.layout(events)
        #expect(layout.contour.left == -layout.contour.right)
        #expect(layout.contour.right >= 92.5)
        #expect(layout.contour.bottom >= 32)
    }

    @Test(arguments: situations)
    func everythingFitsTheWindow(events: [IslandEvent]) {
        for geometry in [Self.notch, Self.capsule] {
            let box = Self.layout(events, on: geometry).contour.path().boundingBoxOfPath
            #expect(box.width < IslandLayout.canvas.width - 80)
            #expect(box.maxY < IslandLayout.canvas.height - 50)
        }
    }

    @Test func contentStaysInPlaceUnderThePointerAndClearOfTheCamera() {
        for events in [[.activityStarted(.nowPlaying)], [Self.volume]] as [[IslandEvent]] {
            #expect(Self.layout(events).contentFrame == Self.layout(events + [.pointerEntered]).contentFrame)
        }
        let card = Self.layout([.clicked])
        #expect(card.contentFrame.minY == 32)
        #expect(card.contentFrame.maxY == card.contour.bottom)
        #expect(Self.layout([.clicked], on: Self.capsule).contentFrame.minY == Self.capsule.gap)
    }

    @Test(arguments: [IslandEvent.paused(true), .concealed(true)])
    func nothingIsLeftWhenTheIslandIsAway(event: IslandEvent) {
        let forced = NotchGeometry(screen: NotchGeometryTests.external, forceDrawnNotch: true)
        #expect(Self.layout([event], on: forced).contour.path().isEmpty)
        #expect(Self.layout([event], on: Self.capsule).contour.path().boundingBoxOfPath.maxY < 0)
        #expect(!Self.layout([.concealed(true), Self.volume], on: forced).contour.path().isEmpty)
    }

    @Test(arguments: [IslandEvent.paused(true), .concealed(true)])
    func onlyTheCameraStillTakesTheRightClickWhenTheIslandIsAway(event: IslandEvent) {
        let tuned = NotchGeometry(screen: NotchGeometryTests.builtIn, tuning: NotchTuning(width: 20, height: 20))
        for geometry in [Self.notch, tuned] {
            #expect(Self.layout([event], on: geometry).contour.body == CGRect(x: -92.5, y: 0, width: 185, height: 32))
        }
    }

    @Test func indicatorGetsItsOwnRowUnderTheOpenCard() throws {
        for geometry in [Self.notch, Self.capsule] {
            let calm = Self.layout([.clicked], on: geometry)
            let busy = Self.layout([.clicked, Self.volume], on: geometry)
            let row = try #require(busy.row)
            #expect(calm.row == nil)
            #expect(busy.content == .card)
            #expect(busy.contentFrame == calm.contentFrame)
            #expect(busy.contour.width == calm.contour.width)
            #expect(row.minY == calm.contour.bottom)
            #expect(row.maxY == busy.contour.bottom)
        }
        #expect(Self.layout([Self.volume]).row == nil)
        #expect(Self.layout([.clicked, .overlay(.alert(.device), seconds: 1)]).row == nil)
    }

    @Test func hoverAddsTheSameAmountToAnyClosedShape() {
        for events in [[], [.activityStarted(.nowPlaying)], [Self.volume]] as [[IslandEvent]] {
            let calm = Self.layout(events).contour
            let raised = Self.layout(events + [.pointerEntered]).contour
            #expect(raised.width - calm.width == 12)
            #expect(raised.height - calm.height == 4)
        }
    }

    @Test func compactWidthHonoursTheLimit() {
        let state = Self.state([.activityStarted(.nowPlaying)])
        #expect(IslandLayout(state: state, geometry: Self.notch).contour.width == 265)
        #expect(IslandLayout(state: state, geometry: Self.notch, maximumWing: 30).contour.width == 245)
    }

    @Test func restingCapsuleIsAboveTheScreen() {
        #expect(Self.layout([], on: Self.capsule).contour.bottom < 0)
        #expect(Self.layout([.pointerEntered], on: Self.capsule).contour.top == 6)
    }

    @Test func pullingDownStretchesAndPullingUpShrinks() {
        let calm = Self.layout([])
        #expect(calm.pulled(.down, by: 30).contour.height > calm.contour.height + 10)
        let card = Self.layout([.clicked])
        #expect(card.pulled(.up, by: 30).contour.height < card.contour.height - 10)
        #expect(card.pulled(.up, by: 100_000).contour.height > 0)
        #expect(calm.pulled(.right, by: 30).contour.left == calm.contour.left)
    }
}
