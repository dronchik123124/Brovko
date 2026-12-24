import LiveNotchCore
import CoreGraphics
import Foundation
import ImageIO

/// A cover that is ready to be drawn.
struct Cover: Equatable, Sendable {
    let id: Int
    let image: CGImage
    /// The color for the wave.
    let tint: BarColor

    static func == (one: Cover, other: Cover) -> Bool { one.id == other.id }
}

/// Decodes covers. A large one takes up to a tenth of a second, so it never happens on the main thread.
actor CoverReader {
    /// Twice the largest place a cover has in the island, with some room to spare.
    private static let side = 144
    private static let sampleSide = 32
    private static let capacity = 6

    private var known: [Cover] = []

    func cover(of artwork: NowPlaying.Artwork) -> Cover? {
        if let cover = known.first(where: { $0.id == artwork.id }) { return cover }
        guard let image = Self.square(artwork.data), let pixels = Self.pixels(of: image) else {
            Log.media.notice("A cover of \(artwork.data.count) bytes could not be read")
            return nil
        }
        let cover = Cover(id: artwork.id, image: image, tint: CoverColor.pick(from: pixels))
        known = [cover] + known.prefix(Self.capacity - 1)
        return cover
    }

    /// The middle of the picture. Covers from browsers are as wide as the video.
    /// ImageIO finds out the format by itself, because the one the players name is often wrong.
    private static func square(_ data: Data) -> CGImage? {
        guard
            let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue, width > 0,
            let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue, height > 0
        else { return nil }
        let stretch = min(max(width, height) / min(width, height), 4)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(Double(side) * stretch),
        ]
        guard
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            let context = canvas(side)
        else { return nil }
        let scale = Double(side) / Double(min(image.width, image.height))
        let size = CGSize(width: Double(image.width) * scale, height: Double(image.height) * scale)
        let corner = CGPoint(x: (Double(side) - size.width) / 2, y: (Double(side) - size.height) / 2)
        context.draw(image, in: CGRect(origin: corner, size: size))
        return context.makeImage()
    }

    private static func pixels(of image: CGImage) -> [UInt8]? {
        guard let context = canvas(sampleSide) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: sampleSide, height: sampleSide))
        guard let data = context.data else { return nil }
        return Array(UnsafeRawBufferPointer(start: data, count: sampleSide * sampleSide * 4))
    }

    private static func canvas(_ side: Int) -> CGContext? {
        let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        context?.interpolationQuality = .high
        return context
    }
}
