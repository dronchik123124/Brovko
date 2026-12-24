import CoreGraphics
import Testing
@testable import LiveNotchCore

struct IslandContourTests {
    static let card = IslandContour(left: -210, right: 210, bottom: 190, topRadius: 10, bottomRadius: 28)

    @Test func topCornersFlareOutToTheScreenEdge() {
        let path = Self.card.path()
        #expect(path.contains(CGPoint(x: -211, y: 0.5)))
        #expect(path.contains(CGPoint(x: 211, y: 0.5)))
        #expect(!path.contains(CGPoint(x: -211, y: 14)))
        #expect(path.boundingBoxOfPath.minX < -210)
        #expect(path.boundingBoxOfPath.minY == -IslandContour.overhang)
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
        // The outline macOS itself keeps for the 14 inch display, left half, from the top edge down
        let hardware = CGMutablePath()
        hardware.move(to: CGPoint(x: -6.81, y: 0))
        hardware.addCurve(to: CGPoint(x: 0, y: 6.81), control1: CGPoint(x: -1.53, y: 0), control2: CGPoint(x: 0, y: 1.53))
        hardware.addLine(to: CGPoint(x: 0, y: 17.56))
        hardware.addCurve(to: CGPoint(x: 3.02, y: 28.98), control1: CGPoint(x: 0, y: 22.12), control2: CGPoint(x: -0.2, y: 25.76))
        hardware.addCurve(to: CGPoint(x: 14.44, y: 32), control1: CGPoint(x: 6.24, y: 32.2), control2: CGPoint(x: 9.88, y: 32))
        hardware.addLine(to: CGPoint(x: 92.5, y: 32))
        hardware.addLine(to: CGPoint(x: 92.5, y: 0))
        hardware.closeSubpath()
        let ours = IslandLayoutTests.layout([]).contour.path()
        for x in stride(from: CGFloat(-9), to: 92, by: 0.25) {
            for y in stride(from: CGFloat(0.25), to: 34, by: 0.25) where ours.contains(CGPoint(x: x - 92.5, y: y)) {
                let isCovered = hardware.contains(CGPoint(x: x, y: y)) || hardware.contains(CGPoint(x: x + 0.15, y: y - 0.15))
                #expect(isCovered, "visible at \(x), \(y)")
            }
        }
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

    @Test func edgeHasNoLineAlongTheTopOfTheScreen() {
        let attached = IslandContour(left: -100, right: 100, bottom: 60, topRadius: 8, bottomRadius: 20)
        let line = attached.edge().copy(strokingWithWidth: 1, lineCap: .butt, lineJoin: .round, miterLimit: 1)
        #expect(!line.contains(CGPoint(x: 0, y: 0.2)))
        #expect(line.contains(CGPoint(x: 0, y: 60)))
        #expect(attached.path().contains(CGPoint(x: 0, y: 0.2)))
    }

    @Test func pointerAtTheVeryTopIsInside() {
        let shape = IslandContour(left: -100, right: 100, bottom: 60, topRadius: 8, bottomRadius: 20)
        #expect(shape.path().contains(.zero))
        #expect(shape.contains(.zero))
    }
}
