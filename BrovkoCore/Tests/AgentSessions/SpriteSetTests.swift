import Foundation
import Testing
@testable import BrovkoCore

struct SpriteSetTests {
    private static let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func set(_ poses: String, cell: Int = 24) throws -> SpriteSet {
        try SpriteSet(Data(#"{"name":"Test","cell":\#(cell),"poses":{\#(poses)}}"#.utf8), width: 96, height: 72)
    }

    @Test(arguments: ["Characters/brovko", "Characters/claude", "Art/codex/ready"])
    func everyCharacterKnowsEveryPose(path: String) throws {
        let folder = Self.root.appending(path: path)
        let picture = [UInt8](try Data(contentsOf: folder.appending(path: "sheet.png")))
        // The size stands in the header of every PNG
        func number(_ place: Int) -> Int { picture[place..<place + 4].reduce(0) { $0 << 8 + Int($1) } }
        let character = try SpriteSet(Data(contentsOf: folder.appending(path: "character.json")), width: number(16), height: number(20))
        let films = AgentPose.allCases.map { character.steps(for: $0) }
        #expect(Set(films.map { $0.first?.row }).count == AgentPose.allCases.count)
        #expect(films.allSatisfy { $0.last?.times == nil && $0.dropLast().allSatisfy { $0.times != nil } })
        #expect(character.puppySteps.first?.size == 12)
        // The goodbye has to fit into the time the session still has
        #expect(character.steps(for: .leave).compactMap(\.length).reduce(0, +) <= AgentSession.farewell)
    }

    @Test func previewsCoverEveryPoseAndShowOnlyFictionalSessions() {
        let samples = AgentPreview.allCases.map { $0.sessions(at: 123) }
        #expect(Set(AgentPreview.allCases.map(\.pose)) == Set(AgentPose.allCases))
        #expect(samples.flatMap { $0 }.allSatisfy { $0.process == nil && $0.app == nil })
        for preview in AgentPreview.allCases {
            let rows = preview.sessions(at: 123)
            #expect(Set(rows.map(\.id)).count == rows.count)
            #expect(rows.first?.since == 123)
            switch preview {
            case .pose(.sit): #expect(rows.first?.activity == .ready)
            case .pose(.wait): #expect(rows.first?.activity == .asking)
            default: #expect(rows.first?.pose == preview.pose)
            }
        }
        #expect(AgentPreview.helpers.sessions(at: 123).first?.helperCount == 3)
        #expect(AgentPreview.question.sessions(at: 123).first?.tool == "AskUserQuestion")
    }

    @Test func onePoseIsEnough() throws {
        let set = try set(#""sit":{"row":0,"frames":[0],"rate":2}"#)
        for pose in AgentPose.allCases { #expect(set.steps(for: pose).map(\.row) == [0]) }
        #expect(set.puppySteps.isEmpty)
    }

    @Test func aMissingPoseGetsTheNearestOne() throws {
        let set = try set(#""sit":{"row":0,"frames":[0],"rate":2},"work":{"row":1,"frames":[0],"rate":2}"#)
        #expect(set.steps(for: .dig).map(\.row) == [1])
        #expect(set.steps(for: .sleep).map(\.row) == [0])
    }

    @Test func aPoseCanPassIntoAnotherButNeverInACircle() throws {
        let set = try set("""
        "sit":{"row":0,"frames":[0,1],"rate":2},"done":{"row":1,"frames":[0,1,2],"rate":6,"times":4,"then":"sit"},
        "ask":{"row":2,"frames":[0],"rate":2,"times":1,"then":"wait"},"wait":{"row":1,"frames":[0],"rate":2,"times":1,"then":"ask"}
        """)
        let done = set.steps(for: .done)
        #expect(done.map(\.row) == [1, 0])
        #expect(done.first?.length == 2)
        #expect(set.steps(for: .ask).map(\.times) == [1, nil])
    }

    @Test(arguments: [
        #""work":{"row":0,"frames":[0],"rate":2}"#, #""sit":{"row":3,"frames":[0],"rate":2}"#, #""sit":{"row":0,"frames":[4],"rate":2}"#,
        #""sit":{"row":0,"frames":[],"rate":2}"#, #""sit":{"row":0,"frames":[0],"rate":0}"#, #""sit":{"row":-1,"frames":[0],"rate":2}"#,
        #""sit":{"row":0,"frames":[0],"rate":2,"size":40}"#,
    ])
    func aDescriptionThatDoesNotFitItsPictureIsRefused(poses: String) {
        #expect(throws: (any Error).self) { try set(poses) }
    }
}
