#!/usr/bin/env swift
// Lays out the window of the disk image: scripts/disk-image.swift "/Volumes/Live Notch"
//
// Draws the picture behind the icons and writes the .DS_Store where Finder keeps the places of things.
// The usual way is a script that moves the icons in a real window of Finder. It needs a permission and a screen,
// and this one works on a server too.

import AppKit
import CoreText

let window = CGSize(width: 660, height: 430)
let icons = (size: 112.0, app: CGPoint(x: 172, y: 208), folder: CGPoint(x: 488, y: 208))
let hints = [
    "macOS stops the first launch. Then open System Settings > Privacy & Security > Open Anyway",
    "Перший запуск macOS зупинить. Тоді відкрий Системні параметри > Приватність і безпека > Все одно відкрити",
]

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("disk-image.swift: \(message)\n".utf8))
    exit(1)
}

// The picture

func draw(in context: CGContext) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    func color(_ red: Double, _ green: Double, _ blue: Double, _ alpha: Double = 1) -> CGColor {
        CGColor(colorSpace: space, components: [red, green, blue, alpha])!
    }
    func gradient(_ colors: [CGColor], _ places: [CGFloat]) -> CGGradient {
        CGGradient(colorsSpace: space, colors: colors as CFArray, locations: places)!
    }
    func light(_ red: Double, _ green: Double, _ blue: Double, at center: CGPoint, radius: Double) {
        let light = gradient([color(red, green, blue, 0.6), color(red, green, blue, 0)], [0, 1])
        context.drawRadialGradient(light, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
    }

    let sky = gradient([color(0.34, 0.38, 0.95), color(0.42, 0.33, 0.80), color(0.30, 0.22, 0.60)], [0, 0.45, 1])
    context.drawLinearGradient(sky, start: .zero, end: CGPoint(x: 0, y: window.height), options: .drawsAfterEndLocation)
    light(0.30, 0.74, 1, at: CGPoint(x: 90, y: 30), radius: 300)
    light(1, 0.50, 0.62, at: CGPoint(x: 580, y: 40), radius: 320)
    light(1, 0.72, 0.44, at: CGPoint(x: 660, y: 0), radius: 190)

    // The notch looks at what has to be done
    let notch = CGRect(x: window.width / 2 - 82, y: -20, width: 164, height: 74)
    context.setShadow(offset: CGSize(width: 0, height: -4), blur: 18, color: color(0, 0, 0, 0.35))
    context.addPath(CGPath(roundedRect: notch, cornerWidth: 22, cornerHeight: 22, transform: nil))
    context.setFillColor(color(0, 0, 0))
    context.fillPath()
    context.setShadow(offset: .zero, blur: 0, color: nil)
    context.setFillColor(color(1, 1, 1))
    for shift in [-14.0, 14] {
        let eye = CGRect(x: window.width / 2 + shift - 4.5, y: 21, width: 9, height: 22)
        context.addPath(CGPath(roundedRect: eye, cornerWidth: 4.5, cornerHeight: 4.5, transform: nil))
    }
    context.fillPath()

    // Finder writes the names in black over a picture, in the dark look too
    for icon in [icons.app, icons.folder] {
        let plate = CGRect(x: icon.x - 92, y: icon.y - 78, width: 184, height: 178)
        context.addPath(CGPath(roundedRect: plate, cornerWidth: 34, cornerHeight: 34, transform: nil))
    }
    context.setFillColor(color(1, 1, 1, 0.36))
    context.fillPath()

    context.setStrokeColor(color(1, 1, 1, 0.9))
    context.setLineWidth(7)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    let middle = CGPoint(x: (icons.app.x + icons.folder.x) / 2, y: icons.app.y)
    context.move(to: CGPoint(x: middle.x - 32, y: middle.y))
    context.addLine(to: CGPoint(x: middle.x + 32, y: middle.y))
    context.move(to: CGPoint(x: middle.x + 12, y: middle.y - 22))
    context.addLine(to: CGPoint(x: middle.x + 34, y: middle.y))
    context.addLine(to: CGPoint(x: middle.x + 12, y: middle.y + 22))
    context.strokePath()

    for (number, hint) in hints.enumerated() {
        let font = NSFont.systemFont(ofSize: 11, weight: .medium)
        let text = NSAttributedString(string: hint, attributes: [.font: font, .foregroundColor: NSColor(white: 1, alpha: 0.86)])
        let line = CTLineCreateWithAttributedString(text)
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        guard width < window.width - 24 else { fail("A hint is too long: \(hint)") }
        context.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        context.textPosition = CGPoint(x: (window.width - width) / 2, y: window.height - 40 + Double(number) * 18)
        CTLineDraw(line, context)
    }
}

/// The same picture for usual and for Retina displays in one file.
func picture() -> Data {
    // Taller than the window, whose title bar is not equally high in every macOS
    let size = CGSize(width: window.width, height: window.height + 40)
    let images = [1, 2].map { scale in
        let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!.retagging(with: .sRGB)!
        let context = NSGraphicsContext(bitmapImageRep: image)!.cgContext
        context.scaleBy(x: Double(scale), y: Double(scale))
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        draw(in: context)
        image.size = size
        return image
    }
    return NSBitmapImageRep.representationOfImageReps(in: images, using: .tiff, properties: [.compressionMethod: NSBitmapImageRep.TIFFCompression.lzw.rawValue])!
}

// The file of Finder: one page of a tree inside a small file system

struct Record {
    let file: String
    let code: String
    let type: String
    let value: Data

    init(_ file: String, _ code: String, blob: Data) {
        (self.file, self.code, type, value) = (file, code, "blob", Data(UInt32(blob.count)) + blob)
    }

    init(_ file: String, _ code: String, number: UInt32) {
        (self.file, self.code, type, value) = (file, code, "long", Data(number))
    }

    init(_ file: String, at place: CGPoint) {
        self.init(file, "Iloc", blob: Data(UInt32(place.x)) + Data(UInt32(place.y)) + Data(.max) + Data(0xFFFF_0000))
    }

    var data: Data {
        Data(UInt32(file.utf16.count)) + file.utf16.reduce(into: Data()) { $0.append(contentsOf: [UInt8($1 >> 8), UInt8($1 & 0xFF)]) }
            + Data(code.utf8) + Data(type.utf8) + value
    }
}

extension Data {
    init(_ number: UInt32) { self = Swift.withUnsafeBytes(of: number.bigEndian) { Data($0) } }

    func padded(to size: Int) -> Data {
        guard count <= size else { fail("The .DS_Store has no room for \(count) bytes") }
        return self + Data(count: size - count)
    }
}

func store(_ records: [Record]) -> Data {
    let sorted = records.sorted { ($0.file.lowercased(), $0.code) < ($1.file.lowercased(), $1.code) }
    // Every block starts at a multiple of its size, and the size is a power of two
    let (tree, root, page) = ((at: 0x20, power: 5), (at: 0x800, power: 11), (at: 0x1000, power: 12))

    let blocks = [root, tree, page].map { Data(UInt32($0.at | $0.power)) }
    var info = Data(UInt32(blocks.count)) + Data(0) + blocks.reduce(Data(), +).padded(to: 256 * 4)
    info += Data(1) + Data([4]) + Data("DSDB".utf8) + Data(1)
    for power in 0..<32 {
        // What is left between the blocks and behind them, up to the two gigabytes that such a file may have
        let isFree = (6...10).contains(power) || (13...30).contains(power)
        info += isFree ? Data(1) + Data(UInt32(1) << UInt32(power)) : Data(0)
    }

    let head = Data("Bud1".utf8) + Data(UInt32(root.at)) + Data(UInt32(1 << root.power)) + Data(UInt32(root.at)) + Data(count: 16)
    let top = [2, 0, UInt32(sorted.count), 1, 0x1000].reduce(Data()) { $0 + Data($1) }
    let leaf = Data(0) + Data(UInt32(sorted.count)) + sorted.reduce(Data()) { $0 + $1.data }
    return Data(1) + ((head.padded(to: tree.at) + top).padded(to: root.at) + info).padded(to: page.at) + leaf.padded(to: 1 << page.power)
}

/// The older way to point at a file. Finder of some versions looks only at it.
func alias(of file: URL) -> Data? {
    typealias Make = @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>, UInt32, UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutableRawPointer>?>, UnsafeMutableRawPointer?) -> Int16
    typealias Size = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer>) -> Int
    let services = dlopen("/System/Library/Frameworks/CoreServices.framework/CoreServices", RTLD_NOW)
    guard let make = dlsym(services, "FSNewAliasFromPath"), let size = dlsym(services, "GetAliasSize") else { return nil }
    var handle: UnsafeMutablePointer<UnsafeMutableRawPointer>?
    guard unsafeBitCast(make, to: Make.self)(nil, file.path, 0, &handle, nil) == 0, let handle else { return nil }
    return Data(bytes: handle.pointee, count: unsafeBitCast(size, to: Size.self)(handle))
}

func list(_ values: [String: Any]) throws -> Data {
    try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
}

guard CommandLine.arguments.count == 2 else { fail("Give the folder of the mounted image") }
let volume = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
let contents = try FileManager.default.contentsOfDirectory(atPath: volume.path)
guard let app = contents.first(where: { $0.hasSuffix(".app") }) else { fail("There is no app in \(volume.path)") }

let folder = volume.appending(path: ".background")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let background = folder.appending(path: "background.tiff")
try picture().write(to: background)

var look: [String: Any] = [
    "viewOptionsVersion": 1, "backgroundType": 2, "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0,
    "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0, "arrangeBy": "none", "showIconPreview": true, "showItemInfo": false,
    "labelOnBottom": true, "textSize": 13.0, "iconSize": icons.size, "scrollPositionX": 0.0, "scrollPositionY": 0.0,
]
look["backgroundImageAlias"] = alias(of: background)
let frame: [String: Any] = [
    "WindowBounds": "{{240, 180}, {\(Int(window.width)), \(Int(window.height) + 28)}}", "SidebarWidth": 0, "ShowSidebar": false,
    "ContainerShowSidebar": false, "ShowToolbar": false, "ShowStatusBar": false, "ShowPathbar": false, "ShowTabView": false,
    "PreviewPaneVisibility": false,
]
let bookmark = try background.bookmarkData(options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
try store([
    Record(".", "bwsp", blob: list(frame)), Record(".", "icvp", blob: list(look)), Record(".", "pBBk", blob: bookmark),
    Record(".", "vSrn", number: 1), Record(app, at: icons.app), Record("Applications", at: icons.folder),
]).write(to: volume.appending(path: ".DS_Store"))
