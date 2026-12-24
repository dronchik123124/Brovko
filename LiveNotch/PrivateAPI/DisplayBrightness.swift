import CoreGraphics
import Foundation

/// The brightness of the built-in display. macOS has no public way to change it.
struct DisplayBrightness {
    private typealias CanChange = @convention(c) (CGDirectDisplayID) -> Bool
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Change = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private let canChange: CanChange
    private let get: Get
    private let changeSmoothly: Change

    init?() {
        guard
            let library = PrivateLibrary("DisplayServices"),
            let canChange = library.function("DisplayServicesCanChangeBrightness", as: CanChange.self),
            let get = library.function("DisplayServicesGetBrightness", as: Get.self),
            let changeSmoothly = library.function("DisplayServicesSetBrightnessSmooth", as: Change.self)
        else { return nil }
        self.canChange = canChange
        self.get = get
        self.changeSmoothly = changeSmoothly
    }

    func level(of display: CGDirectDisplayID) -> Double? {
        // A failed call leaves the value alone. A good one may be a hair above 1.
        var level: Float = -1
        guard canChange(display), get(display, &level) == 0, level >= 0 else { return nil }
        return min(Double(level), 1)
    }

    /// Despite its name in the library, the call wants the distance and not the new level.
    func move(_ display: CGDirectDisplayID, by distance: Double) -> Bool {
        changeSmoothly(display, Float(distance)) == 0
    }
}
