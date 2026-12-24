#!/usr/bin/env -S swift -O
// Draws the devices that the island shows in 3D: scripts/devices.swift [name ...] [--preview file.png]
//
// Reads Art/devices and writes Devices, which is what the app loads. See Art/README.md.
// With --preview it only shows the devices large and from a few sides, and changes nothing in Devices.
// Needs a Mac with a graphics card that knows Metal and ray tracing.

import CoreGraphics
import Foundation
import ImageIO
import Metal
import simd
import UniformTypeIdentifiers

/// Twice the size on the island in points, so on a Retina display one pixel of the file is one pixel of the screen.
let cell = (width: 70, height: 52)

/// A turn is fast at first and glides to its end, where the eye would notice every step.
/// So the views are close together near 0, the way the device stands at rest, and further apart behind it.
let angles: [Double] = {
    var angles = [0.0]
    while angles[angles.count - 1] < 175 { angles.append(angles[angles.count - 1] + min(max(angles[angles.count - 1] / 16, 0.5), 6)) }
    return angles.dropFirst().reversed().map { -($0 * 10).rounded() / 10 } + [0]
}()

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("devices.swift: \(message)\n".utf8))
    exit(1)
}

struct Picture {
    let width: Int
    let height: Int
    var pixels: [UInt8]

    /// The views in which something touches the edge. On the screen it would look cut off.
    func full(cellWidth: Int) -> [Int] {
        var views: Set<Int> = []
        for y in 0..<height {
            for x in 0..<width where pixels[(y * width + x) * 4 + 3] > 0 {
                let column = x % cellWidth
                if column == 0 || column == cellWidth - 1 || y == 0 || y == height - 1 { views.insert(x / cellWidth) }
            }
        }
        return views.sorted()
    }

    func write(to url: URL) {
        let image = CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
            provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )!
        let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { fail("cannot write \(url.path)") }
    }
}

/// What stands next to a .glb file: whose it is, how the device stands and what its materials are painted with.
struct Description: Decodable {
    /// Some nodes of the file that stay together. With parts, everything else in the file is left out.
    struct Part: Decodable {
        var names: [String]
        /// Where the middle goes, on the floor.
        var at: [Float]
        /// In degrees, around the middle.
        var turn: Float
    }

    var source: String
    var pitch: Float
    var yaw: Float
    var zoom: Float
    var shift: [Float]
    var paints: [String]
    var parts: [Part]?

    /// The same words that the files of our own devices begin with.
    var words: String {
        """
        constant float PITCH = \(pitch), YAW = \(yaw), ZOOM = \(zoom);
        constant float2 SHIFT = float2(\(shift[0]), \(shift[1]));
        constant int PAINTS[] = {\(paints.joined(separator: ", "))};
        """
    }
}

/// The triangles of a .glb file, three corners for each.
struct Mesh {
    var places: [SIMD3<Float>] = []
    var ups: [SIMD3<Float>] = []
    var materials: [UInt32] = []

    private struct File: Decodable {
        struct Scene: Decodable { var nodes: [Int] }
        struct Node: Decodable {
            var name: String?
            var children: [Int]?
            var mesh: Int?
            var matrix, rotation, scale, translation: [Float]?
        }
        struct Shape: Decodable { var primitives: [Primitive] }
        struct Primitive: Decodable {
            var attributes: [String: Int]
            var indices, material: Int?
        }
        struct Accessor: Decodable { var bufferView, byteOffset: Int?; var componentType, count: Int }
        struct View: Decodable { var byteOffset, byteStride: Int? }

        var scenes: [Scene]
        var nodes: [Node]
        var meshes: [Shape]
        var accessors: [Accessor]
        var bufferViews: [View]
    }

    init(_ url: URL, parts: [Description.Part]) throws {
        let data = try Data(contentsOf: url)
        let length = Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 12, as: UInt32.self) })
        let file = try JSONDecoder().decode(File.self, from: data.subdata(in: 20..<20 + length))
        let numbers = data.subdata(in: 28 + length..<data.count)
        var owned = Array(repeating: [Int](), count: parts.count)
        for node in file.scenes[0].nodes { add(node, of: file, numbers, under: matrix_identity_float4x4, to: nil, parts, &owned) }
        for (part, corners) in zip(parts, owned) {
            guard !corners.isEmpty else { fail("\(url.lastPathComponent) has none of \(part.names.joined(separator: ", "))") }
            let low = corners.reduce(places[corners[0]]) { simd_min($0, places[$1]) }
            let high = corners.reduce(places[corners[0]]) { simd_max($0, places[$1]) }
            let middle = (low + high) / 2, spin = simd_quatf(angle: part.turn * .pi / 180, axis: [0, 1, 0])
            for corner in corners {
                places[corner] = spin.act(places[corner] - middle) + SIMD3(part.at[0], middle.y, part.at[1])
                ups[corner] = spin.act(ups[corner])
            }
        }

        let low = places.reduce(places[0], simd_min), high = places.reduce(places[0], simd_max)
        // As high as our own devices are
        let middle = (low + high) / 2, scale = 2 / (high.y - low.y)
        for index in places.indices { places[index] = (places[index] - middle) * scale }
    }

    private mutating func add(
        _ index: Int, of file: File, _ numbers: Data, under parent: simd_float4x4, to owner: Int?,
        _ parts: [Description.Part], _ owned: inout [[Int]]
    ) {
        let node = file.nodes[index], place = parent * Self.matrix(of: node), first = places.count
        let owner = parts.firstIndex { $0.names.contains(node.name ?? "") } ?? owner
        for primitive in node.mesh.map({ file.meshes[$0].primitives }) ?? [] where parts.isEmpty || owner != nil {
            let points = Self.vectors(primitive.attributes["POSITION"]!, of: file, numbers).map { simd_make_float3(place * SIMD4($0, 1)) }
            let turn = simd_float3x3(simd_make_float3(place.columns.0), simd_make_float3(place.columns.1), simd_make_float3(place.columns.2))
            let ups = Self.vectors(primitive.attributes["NORMAL"]!, of: file, numbers).map { simd_normalize(turn.inverse.transpose * $0) }
            for corner in primitive.indices.map({ Self.indices($0, of: file, numbers) }) ?? Array(0..<points.count) {
                places.append(points[corner])
                self.ups.append(ups[corner])
            }
            materials += Array(repeating: UInt32(primitive.material ?? 0), count: places.count / 3 - materials.count)
        }
        if let owner { owned[owner] += first..<places.count }
        for child in node.children ?? [] { add(child, of: file, numbers, under: place, to: owner, parts, &owned) }
    }

    private static func matrix(of node: File.Node) -> simd_float4x4 {
        if let m = node.matrix { return simd_float4x4((0..<4).map { SIMD4(m[$0 * 4], m[$0 * 4 + 1], m[$0 * 4 + 2], m[$0 * 4 + 3]) }) }
        let r = node.rotation ?? [0, 0, 0, 1], s = node.scale ?? [1, 1, 1], t = node.translation ?? [0, 0, 0]
        var matrix = simd_float4x4(simd_quatf(ix: r[0], iy: r[1], iz: r[2], r: r[3])) * simd_float4x4(diagonal: [s[0], s[1], s[2], 1])
        matrix.columns.3 = [t[0], t[1], t[2], 1]
        return matrix
    }

    private static func vectors(_ index: Int, of file: File, _ numbers: Data) -> [SIMD3<Float>] {
        let accessor = file.accessors[index], view = file.bufferViews[accessor.bufferView!]
        let start = (view.byteOffset ?? 0) + (accessor.byteOffset ?? 0), stride = view.byteStride ?? 12
        return numbers.withUnsafeBytes { bytes in
            (0..<accessor.count).map { item in
                let at = start + item * stride
                return SIMD3(
                    bytes.loadUnaligned(fromByteOffset: at, as: Float.self), bytes.loadUnaligned(fromByteOffset: at + 4, as: Float.self),
                    bytes.loadUnaligned(fromByteOffset: at + 8, as: Float.self)
                )
            }
        }
    }

    private static func indices(_ index: Int, of file: File, _ numbers: Data) -> [Int] {
        let accessor = file.accessors[index], start = (file.bufferViews[accessor.bufferView!].byteOffset ?? 0) + (accessor.byteOffset ?? 0)
        return numbers.withUnsafeBytes { bytes in
            (0..<accessor.count).map { item in
                switch accessor.componentType {
                case 5121: Int(bytes[start + item])
                case 5123: Int(bytes.loadUnaligned(fromByteOffset: start + item * 2, as: UInt16.self))
                default: Int(bytes.loadUnaligned(fromByteOffset: start + item * 4, as: UInt32.self))
                }
            }
        }
    }
}

final class Camera {
    struct Shot { var width, height, first, count: UInt32 }

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLComputePipelineState
    private var stage: (mesh: MTLAccelerationStructure, ups: MTLBuffer, materials: MTLBuffer)?

    init(_ name: String, art: URL) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(), device.supportsRaytracing else {
            fail("there is no graphics card for this here")
        }
        self.device = device
        self.queue = queue
        func read(_ part: String) throws -> String {
            try "#line 1 \"\(part).metal\"\n" + String(contentsOf: art.appending(path: "\(part).metal"), encoding: .utf8)
        }
        var parts = [try read("studio/paints")]
        var mesh: Mesh?
        if let text = try? Data(contentsOf: art.appending(path: "\(name).json")) {
            let description = try JSONDecoder().decode(Description.self, from: text), file = art.appending(path: "\(name).glb")
            guard FileManager.default.fileExists(atPath: file.path) else { fail("\(file.path) is missing, it comes from \(description.source)") }
            mesh = try Mesh(file, parts: description.parts ?? [])
            parts += [description.words, try read("studio/mesh")]
        } else {
            parts += [try read("studio/shapes"), try read(name)]
        }
        parts.append(try read("studio/camera"))
        let library = try device.makeLibrary(source: parts.joined(separator: "\n"), options: nil)
        pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "photograph")!)
        if let mesh { stage = build(mesh) }
    }

    private func build(_ mesh: Mesh) -> (MTLAccelerationStructure, MTLBuffer, MTLBuffer) {
        func buffer(_ vectors: [SIMD3<Float>]) -> MTLBuffer {
            let floats = vectors.flatMap { [$0.x, $0.y, $0.z] }
            return device.makeBuffer(bytes: floats, length: floats.count * 4, options: .storageModeShared)!
        }
        let geometry = MTLAccelerationStructureTriangleGeometryDescriptor()
        geometry.vertexBuffer = buffer(mesh.places)
        geometry.vertexStride = 12
        geometry.triangleCount = mesh.materials.count
        let descriptor = MTLPrimitiveAccelerationStructureDescriptor()
        descriptor.geometryDescriptors = [geometry]
        let sizes = device.accelerationStructureSizes(descriptor: descriptor)
        let structure = device.makeAccelerationStructure(size: sizes.accelerationStructureSize)!
        let commands = queue.makeCommandBuffer()!, encoder = commands.makeAccelerationStructureCommandEncoder()!
        encoder.build(
            accelerationStructure: structure, descriptor: descriptor,
            scratchBuffer: device.makeBuffer(length: sizes.buildScratchBufferSize, options: .storageModePrivate)!, scratchBufferOffset: 0
        )
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        return (structure, buffer(mesh.ups), device.makeBuffer(bytes: mesh.materials, length: mesh.materials.count * 4, options: .storageModeShared)!)
    }

    /// One picture with a view for every angle, side by side.
    func photograph(width: Int, height: Int, turns: [Double], samples: Int) -> Picture {
        let size = (width: width * turns.count, height: height)
        let film = device.makeBuffer(length: size.width * size.height * 16, options: .storageModeShared)!
        let radians = turns.map { Float($0 * .pi / 180) }
        // In small portions, or the screen would freeze meanwhile
        let portion = 16
        for first in stride(from: 0, to: samples, by: portion) {
            var shot = Shot(width: UInt32(width), height: UInt32(height), first: UInt32(first), count: UInt32(portion))
            let commands = queue.makeCommandBuffer()!, encoder = commands.makeComputeCommandEncoder()!
            encoder.setComputePipelineState(pipeline)
            encoder.setBytes(&shot, length: MemoryLayout<Shot>.stride, index: 0)
            encoder.setBytes(radians, length: radians.count * 4, index: 1)
            encoder.setBuffer(film, offset: 0, index: 2)
            if let stage {
                encoder.setAccelerationStructure(stage.mesh, bufferIndex: 3)
                encoder.setBuffer(stage.ups, offset: 0, index: 4)
                encoder.setBuffer(stage.materials, offset: 0, index: 5)
            }
            encoder.dispatchThreads(
                MTLSize(width: size.width, height: size.height, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)
            )
            encoder.endEncoding()
            commands.commit()
            commands.waitUntilCompleted()
            if let error = commands.error { fail("\(error)") }
        }

        let light = film.contents().bindMemory(to: SIMD4<Float>.self, capacity: size.width * size.height)
        var pixels = [UInt8](repeating: 0, count: size.width * size.height * 4)
        for index in 0..<size.width * size.height where light[index].w > 0 {
            let color = light[index] / light[index].w
            for channel in 0..<3 {
                // Bright places get closer to white without ever turning into a flat spot
                let value = 1 - exp(-1.55 * color[channel])
                let encoded = value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055
                pixels[index * 4 + channel] = UInt8((encoded * 255).rounded())
            }
            pixels[index * 4 + 3] = UInt8((light[index].w / Float(samples) * 255).rounded())
        }
        return Picture(width: size.width, height: size.height, pixels: pixels)
    }
}

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let art = root.appending(path: "Art/devices"), target = root.appending(path: "Devices")

var names = Array(CommandLine.arguments.dropFirst())
var preview: URL?
if let index = names.firstIndex(of: "--preview") {
    guard index + 1 < names.count else { fail("--preview needs a file name") }
    preview = URL(filePath: names[index + 1])
    names.removeSubrange(index...index + 1)
}
let known = Set(((try? FileManager.default.contentsOfDirectory(atPath: art.path)) ?? [])
    .filter { $0.hasSuffix(".metal") || $0.hasSuffix(".json") }.map { String($0.prefix { $0 != "." }) }).sorted()
if let stranger = names.first(where: { !known.contains($0) }) { fail("there is no \(stranger) in \(art.path)") }
if names.isEmpty {
    names = known.filter { name in
        func exists(_ file: String) -> Bool { FileManager.default.fileExists(atPath: art.appending(path: file).path) }
        let isHere = !exists("\(name).json") || exists("\(name).glb")
        if !isHere { print("\(name) stays as it is, because its model is not here. See Art/README.md") }
        return isHere
    }
}

do {
    if let preview {
        let rows = try names.map { name in
            try Camera(name, art: art).photograph(width: cell.width * 5, height: cell.height * 5, turns: [0, -40, -90, -179], samples: 768)
        }
        Picture(width: rows[0].width, height: rows.reduce(0) { $0 + $1.height }, pixels: rows.flatMap(\.pixels)).write(to: preview)
    } else {
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
        for name in names {
            let sheet = try Camera(name, art: art)
                .photograph(width: cell.width, height: cell.height, turns: angles, samples: 2048)
            let full = sheet.full(cellWidth: cell.width).map { String(format: "%g", angles[$0]) }
            if !full.isEmpty { print("\(name) does not fit into the picture at \(full.joined(separator: ", "))") }
            sheet.write(to: target.appending(path: "\(name).png"))
        }
        let numbers = angles.map { String(format: "%g", $0) }.joined(separator: ", ")
        try """
        {
          "width": \(cell.width),
          "height": \(cell.height),
          "angles": [\(numbers)]
        }

        """.write(to: target.appending(path: "views.json"), atomically: true, encoding: .utf8)
    }
} catch {
    fail("\(error)")
}
