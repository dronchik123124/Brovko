import Foundation

/// The description that lies next to the picture of a character: which frames make up each pose.
///
/// The picture is a grid of square cells, one row for each pose. Another character is another picture
/// with its description, and nothing in the code knows more about it than this.
public struct SpriteSet: Equatable, Sendable {
    public enum Trouble: Error { case unusable }

    /// A piece of film. The last one of a pose goes on until something else happens.
    public struct Step: Equatable, Sendable {
        public var row: Int
        /// The part of the cell that is used, counted from its left top corner.
        public var size: Int
        public var frames: [Int]
        /// Frames a second.
        public var rate: Double
        /// Nothing for the last step.
        public var times: Int?

        public var filmLength: Double { Double(frames.count) / rate }
        public var length: Double? { times.map { filmLength * Double($0) } }
    }

    private struct Pose: Decodable, Equatable {
        var row: Int
        var frames: [Int]
        var rate: Double
        var size: Int?
        var times: Int?
        var then: String?
    }

    private struct File: Decodable {
        var name: String
        var cell: Int
        var poses: [String: Pose]
    }

    public static let puppy = "puppy"

    public let name: String
    public let cell: Int
    private let poses: [String: Pose]

    /// - Parameters:
    ///   - width: of the picture in pixels, as well as `height`. A description that points outside of it is useless.
    public init(_ description: Data, width: Int, height: Int) throws {
        let file = try JSONDecoder().decode(File.self, from: description)
        guard (8...256).contains(file.cell), file.poses[AgentPose.sit.rawValue] != nil else { throw Trouble.unusable }
        for pose in file.poses.values {
            guard
                pose.row >= 0, pose.row < height / file.cell, !pose.frames.isEmpty,
                pose.frames.allSatisfy({ $0 >= 0 && $0 < width / file.cell }),
                (0.1...60).contains(pose.rate), (1...file.cell).contains(pose.size ?? file.cell), (1...1000).contains(pose.times ?? 1)
            else { throw Trouble.unusable }
        }
        name = file.name
        cell = file.cell
        poses = file.poses
    }

    public func steps(for pose: AgentPose) -> [Step] {
        var pose: AgentPose? = pose
        while let wanted = pose, poses[wanted.rawValue] == nil { pose = wanted.stand }
        return steps(from: (pose ?? .sit).rawValue)
    }

    /// Nothing if the character has no puppies.
    public var puppySteps: [Step] { steps(from: Self.puppy) }

    private func steps(from name: String) -> [Step] {
        var steps: [Step] = []
        var seen: Set<String> = []
        var name: String? = name
        while let current = name, seen.insert(current).inserted, let pose = poses[current] {
            steps.append(Step(row: pose.row, size: pose.size ?? cell, frames: pose.frames, rate: pose.rate, times: pose.times ?? 1))
            name = pose.times == nil ? nil : pose.then
        }
        if !steps.isEmpty { steps[steps.count - 1].times = nil }
        return steps
    }
}
