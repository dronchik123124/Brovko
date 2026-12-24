import LiveNotchCore
import CoreGraphics
import Foundation
import ImageIO

/// One device seen from all sides, see `DeviceViews`.
@MainActor
final class DeviceSheet {
    let kind: Device.Kind
    let picture: CGImage
    let views: DeviceViews

    init?(kind: Device.Kind, views: DeviceViews, folder: URL) {
        // Unpacked right here, or the first frames of the notice would wait for it
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard
            let source = CGImageSourceCreateWithURL(folder.appending(path: "\(kind.rawValue).png") as CFURL, nil),
            let picture = CGImageSourceCreateImageAtIndex(source, 0, options),
            picture.width == views.width * views.angles.count, picture.height == views.height
        else {
            Log.notices.error("Cannot use the picture of \(kind.rawValue, privacy: .public)")
            return nil
        }
        self.kind = kind
        self.picture = picture
        self.views = views
    }

    /// Where a view lies, as a part of the whole picture.
    func place(of view: Int) -> CGRect {
        let width = 1 / Double(views.angles.count)
        return CGRect(x: Double(view) * width, y: 0, width: width, height: 1)
    }
}

/// Loads the pictures of the devices and keeps only the last one, because a notice comes a few times a day.
@MainActor
final class DeviceSheets {
    private let folder = Bundle.main.resourceURL?.appending(path: "Devices")
    private var last: DeviceSheet?

    private lazy var views: DeviceViews? = {
        guard let folder, let table = try? Data(contentsOf: folder.appending(path: "views.json")) else { return nil }
        return try? DeviceViews(table)
    }()

    /// Nothing if there is no picture. Then the symbol has to do.
    subscript(kind: Device.Kind) -> DeviceSheet? {
        if let last, last.kind == kind { return last }
        guard let folder, let views, let sheet = DeviceSheet(kind: kind, views: views, folder: folder) else { return nil }
        last = sheet
        return sheet
    }
}
