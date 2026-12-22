import CoreGraphics
import Testing
@testable import BrovkoCore

struct IslandContourTests {
    static let card = IslandContour(left: -210, right: 210, bottom: 190, topRadius: 10, bottomRadius: 28)

    @Test func topCornersFlareOutToTheScreenEdge() {
        let path = Self.card.path()
        #expect(path.contains(CGPoint(x: -211, y: 0.5)))
        #expect(path.contains(CGPoint(x: 211, y: 0.5)))
        #expect(!path.contains(CGPoint(x: -211, y: 14)))
        #expect(path.boundingBoxOfPath.minX < -210)
        #expect(path.boundingBoxOfPath.minY == 0)
    }

    @Test func bottomCornersAreRounded() {
        let path = Self.card.path()
        #expect(!path.contains(CGPoint(x: -208, y: 188)))
        #expect(!path.contains(CGPoint(x: 208, y: 188)))
        #expect(path.contains(CGPoint(x: 0, y: 189)))
        #expect(path.boundingBoxOfPath.maxY == 190)
    }

    @Test func shapeIsSymmetric() {
        let path = Self.card.path()
        for x in stride(from: CGFloat(0.5), through: 225, by: 3) {
            for y in stride(from: CGFloat(0.5), through: 195, by: 3) {
                #expect(path.contains(CGPoint(x: x, y: y)) == path.contains(CGPoint(x: -x, y: y)))
            }
        }
    }

    @Test func restingNotchStaysInsideTheHardware() {
        let box = IslandContour(left: -92.5, right: 92.5, bottom: 32, topRadius: 0, bottomRadius: 12).path().boundingBoxOfPath
        #expect(box == CGRect(x: -92.5, y: 0, width: 185, height: 32))
    }

    @Test func capsuleHasRoundEnds() {
        let path = IslandContour(left: -75, right: 75, top: 6, bottom: 38, topRadius: 16, bottomRadius: 16, isFloating: true).path()
        for angle in stride(from: 0.0, to: 2 * .pi, by: 0.2) where cos(angle) > 0 {
            let edge = CGPoint(x: 59 + 16 * cos(angle), y: 22 + 16 * sin(angle))
            #expect(path.contains(CGPoint(x: edge.x - 0.3 * cos(angle), y: edge.y - 0.3 * sin(angle))))
            #expect(!path.contains(CGPoint(x: edge.x + 0.3 * cos(angle), y: edge.y + 0.3 * sin(angle))))
        }
    }

    @Test(arguments: [CGFloat(1), 4, 9, 16, 20, 33, 60, 190])
    func anyHeightGivesAValidShape(height: CGFloat) {
        let contour = IslandContour(left: -100, right: 100, bottom: height, topRadius: 12, bottomRadius: 28)
        let box = contour.path().boundingBoxOfPath
        #expect(abs(box.maxY - height) < 0.001)
        #expect(contour.path().contains(CGPoint(x: 0, y: height / 2)))
    }

    @Test func collapsedShapeIsEmpty() {
        #expect(IslandContour(left: 5, right: 5, bottom: 20, topRadius: 5, bottomRadius: 5).path().isEmpty)
        #expect(IslandContour(left: -5, right: 5, bottom: 0, topRadius: 5, bottomRadius: 5).path().isEmpty)
    }

    @Test func outlineChangesSmoothlyAsTheCornerRunsOutOfRoom() {
        var previous = Corner(radius: 20, limit: 40)
        for step in 1...300 {
            let next = Corner(radius: 20, limit: 40 - CGFloat(step) * 0.1)
            #expect(abs(next.reach - previous.reach) < 0.12)
            previous = next
        }
    }
}
