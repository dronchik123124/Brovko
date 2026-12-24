import LiveNotchCore
import CoreGraphics
import Foundation
import ImageIO

/// A character with its picture cut into frames.
@MainActor
final class SpriteSheet: Identifiable {
    /// The name of its folder.
    let id: String
    let set: SpriteSet
    private let picture: CGImage
    private var frames: [Place: CGImage] = [:]

    private struct Place: Hashable {
        var row: Int
        var frame: Int
        var size: Int
    }

    init?(folder: URL) {
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        // Anything else that lies in the folder is not a mistake
        guard let description = try? Data(contentsOf: folder.appending(path: "character.json")) else { return nil }
        guard
            let source = CGImageSourceCreateWithURL(folder.appending(path: "sheet.png") as CFURL, nil),
            let picture = CGImageSourceCreateImageAtIndex(source, 0, options), max(picture.width, picture.height) <= 8192,
            let set = try? SpriteSet(description, width: picture.width, height: picture.height)
        else {
            Log.agents.error("Cannot use the character in \(folder.lastPathComponent, privacy: .public)")
            return nil
        }
        id = folder.lastPathComponent
        self.set = set
        self.picture = picture
    }

    func images(of step: SpriteSet.Step) -> [CGImage] {
        step.frames.compactMap { frame in
            let place = Place(row: step.row, frame: frame, size: step.size)
            if let image = frames[place] { return image }
            let image = picture.cropping(to: CGRect(x: frame * set.cell, y: step.row * set.cell, width: step.size, height: step.size))
            frames[place] = image
            return image
        }
    }

    /// The ones that come with the app and the ones that the person has added. An added one may replace ours.
    static func all(added: URL) -> [SpriteSheet] {
        let own = Bundle.main.resourceURL?.appending(path: "Characters")
        let sheets = [own, added].compactMap(\.self).flatMap { folder in
            let characters = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return characters.compactMap(SpriteSheet.init(folder:))
        }
        return Dictionary(sheets.map { ($0.id, $0) }) { $1 }.values.sorted { $0.set.name < $1.set.name }
    }
}
