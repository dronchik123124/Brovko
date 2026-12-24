import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import LiveNotchCore

struct DeviceViewsTests {
    private static let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private static let folder = root.appending(path: "Devices")

    private let views: DeviceViews

    init() throws { views = try DeviceViews(Data(contentsOf: Self.folder.appending(path: "views.json"))) }

    private func views(_ angles: String, width: Int = 80) throws -> DeviceViews {
        try DeviceViews(Data(#"{"width":\#(width),"height":60,"angles":[\#(angles)]}"#.utf8))
    }

    @Test func aDeviceComesRoundFromItsBackAndStops() {
        let film = views.turn(with: Motion().spring(for: .deviceTurn))
        #expect(film.views.first == 0)
        #expect(film.views.last == views.front)
        #expect(views.angles[0] < -170)
        #expect(views.angles[views.front] == 0)
        #expect(film.times.first == 0)
        #expect(zip(film.times, film.times.dropFirst()).allSatisfy { $0 < $1 })
        #expect(film.length > film.times[film.times.count - 1])
        // The shortest notice stays for a second, and by then the device almost looks at the person
        let atOneSecond = film.views[film.times.lastIndex { $0 <= 1 }!]
        #expect(abs(views.angles[atOneSecond]) < 20)
    }

    @Test func aTurnGlidesToTheFrontAndNeverComesBack() {
        let film = views.turn(with: Motion().spring(for: .deviceTurn))
        let angles = film.views.map { views.angles[$0] }
        #expect(zip(angles, angles.dropFirst()).allSatisfy { $0 < $1 })
        // The last part takes its time instead of stopping at once
        let close = film.times[angles.firstIndex { $0 > -20 }!]
        #expect(film.length - close > 0.8)
        #expect(film.length < 2.5)
        // No step is so large that the eye would lose the device
        #expect(zip(angles, angles.dropFirst()).allSatisfy { abs($1 - $0) < 15 })
    }

    @Test func aSlowSpringStillEndsAtTheFront() {
        let film = views.turn(with: SpringCurve(duration: 60, bounce: 0))
        #expect(film.views.last == views.front)
    }

    @Test func theNearestPictureIsChosen() throws {
        let views = try views("-90,-10,0,5")
        #expect(views.view(at: -200) == 0)
        #expect(views.view(at: -51) == 0)
        #expect(views.view(at: -49) == 1)
        #expect(views.view(at: -4) == 2)
        #expect(views.view(at: 3) == 3)
        #expect(views.view(at: 90) == 3)
        #expect(views.front == 2)
    }

    @Test func aTableWithMistakesIsNotUsed() {
        for angles in ["", "0", "-90,-10", "0,10", "-10,-90,0", "-90,0,0"] {
            #expect(throws: (any Error).self) { try views(angles) }
        }
        #expect(throws: (any Error).self) { try views("-90,0", width: 0) }
        #expect(throws: (any Error).self) { try DeviceViews(Data("{}".utf8)) }
    }

    /// Views lie side by side, so whatever touches an edge would show up in the next one.
    @Test(arguments: Device.Kind.allCases)
    func everyDeviceHasItsPicture(kind: Device.Kind) throws {
        let file = Self.folder.appending(path: "\(kind.rawValue).png")
        let source = try #require(CGImageSourceCreateWithURL(file as CFURL, nil))
        let picture = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        try #require(picture.width == views.width * views.angles.count && picture.height == views.height)

        var alpha = [UInt8](repeating: 0, count: picture.width * picture.height)
        let context = try #require(CGContext(
            data: &alpha, width: picture.width, height: picture.height, bitsPerComponent: 8, bytesPerRow: picture.width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
        ))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: picture.width, height: picture.height))
        for view in views.angles.indices {
            var solid = 0, edge = 0
            for y in 0..<views.height {
                for x in 0..<views.width {
                    let value = alpha[y * picture.width + view * views.width + x]
                    if value > 250 { solid += 1 }
                    if x == 0 || y == 0 || x == views.width - 1 || y == views.height - 1 { edge = max(edge, Int(value)) }
                }
            }
            #expect(solid > 300, "view \(view)")
            #expect(edge < 8, "view \(view)")
        }
    }

    /// Their licenses let us show the models as long as we say whose they are.
    @Test func peopleWhoseModelsWeShowAreNamed() throws {
        struct Description: Decodable { var author: String, license: String, source: String }
        let notices = try String(contentsOf: Self.root.appending(path: "THIRD_PARTY_NOTICES.md"), encoding: .utf8)
        let files = try FileManager.default.contentsOfDirectory(at: Self.root.appending(path: "Art/devices"), includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        #expect(!files.isEmpty)
        for file in files {
            let model = try JSONDecoder().decode(Description.self, from: Data(contentsOf: file))
            for words in [model.author, model.license, model.source] { #expect(notices.contains(words), "\(file.lastPathComponent): \(words)") }
        }
    }
}
