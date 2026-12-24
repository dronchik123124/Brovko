import Foundation

/// The table that lies next to the pictures of the devices: how large one view is and from which side each was taken.
///
/// In a picture the views lie side by side. A device turns when they are shown one after another.
public struct DeviceViews: Equatable, Sendable {
    public enum Trouble: Error { case unusable }

    /// Which view to show and when, in seconds from the start. The last one stays.
    public struct Film: Equatable, Sendable {
        public var views: [Int]
        public var times: [Double]
        /// The last view gets a moment of its own, or the film would end before it.
        public var length: Double
    }

    private struct File: Decodable {
        var width: Int
        var height: Int
        var angles: [Double]
    }

    /// Of one view, in pixels.
    public let width: Int
    public let height: Int
    /// In degrees, from the back of the device to its front, which is 0. There may be more behind it.
    public let angles: [Double]

    public init(_ description: Data) throws {
        let file = try JSONDecoder().decode(File.self, from: description)
        guard
            (8...512).contains(file.width), (8...512).contains(file.height), (2...200).contains(file.angles.count),
            zip(file.angles, file.angles.dropFirst()).allSatisfy({ $0 < $1 }),
            file.angles[0] < 0, file.angles.contains(0)
        else { throw Trouble.unusable }
        width = file.width
        height = file.height
        angles = file.angles
    }

    /// The device as it looks when it stands still.
    public var front: Int { view(at: 0) }

    public func view(at angle: Double) -> Int {
        let next = angles.firstIndex { $0 >= angle } ?? angles.count - 1
        return next > 0 && angle - angles[next - 1] < angles[next] - angle ? next - 1 : next
    }

    /// From the back to the front, past it as far as the spring goes, and to rest.
    public func turn(with spring: SpringCurve, framesPerSecond: Double = 60) -> Film {
        var angle = angles[0], velocity = 0.0
        var film = Film(views: [0], times: [0], length: 0)
        // A spring never quite stops, so the end is where it can no longer reach another view
        let longest = Int(framesPerSecond * 5)
        for frame in 1...longest {
            (angle, velocity) = spring.advance(value: angle, velocity: velocity, target: 0, by: 1 / framesPerSecond)
            let view = view(at: angle)
            guard view != film.views.last else { continue }
            film.views.append(view)
            film.times.append(Double(frame) / framesPerSecond)
        }
        if film.views.last != front {
            film.views.append(front)
            film.times.append(Double(longest) / framesPerSecond)
        }
        film.length = film.times[film.times.count - 1] + 1 / framesPerSecond
        return film
    }
}
