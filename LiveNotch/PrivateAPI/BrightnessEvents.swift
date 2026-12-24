import CoreGraphics
import Foundation

/// Hears when a person changes the brightness of a display. The changes that follow the light in the room
/// come under another name, about 120 times a second, so this one never asks for them.
@MainActor
final class BrightnessEvents {
    // Without Sendable the compiler would let the callback touch the main actor from another thread
    private typealias Callback = @convention(c) @Sendable (
        UnsafeRawPointer?, UnsafeMutableRawPointer?, CFString?, UnsafeRawPointer?, CFDictionary?
    ) -> Void
    private typealias Register = @convention(c) (CGDirectDisplayID, UnsafeMutableRawPointer?, CFString, Callback) -> Int32
    private typealias Unregister = @convention(c) (CGDirectDisplayID, UnsafeMutableRawPointer?, CFString) -> Int32

    private static let key = "DisplayServicesUserBrightness"
    private static var changed: (@MainActor (Double) -> Void)?

    private let display: CGDirectDisplayID
    private let unregister: Unregister

    /// Only one display can be followed at a time.
    init?(display: CGDirectDisplayID, changed: @escaping @MainActor (Double) -> Void) {
        guard
            let library = PrivateLibrary("DisplayServices"),
            let register = library.function("DisplayServicesRegisterForNotification", as: Register.self),
            let unregister = library.function("DisplayServicesUnregisterForNotification", as: Unregister.self)
        else { return nil }
        self.display = display
        self.unregister = unregister
        let status = register(display, Self.mark(of: display), Self.key as CFString) { _, _, _, _, info in
            guard let level = ((info as NSDictionary?)?["value"] as? NSNumber)?.doubleValue else { return }
            Task { @MainActor in BrightnessEvents.changed?(level) }
        }
        guard status == 0 else { return nil }
        Self.changed = changed
    }

    func stop() {
        _ = unregister(display, Self.mark(of: display), Self.key as CFString)
        Self.changed = nil
    }

    /// The library only compares this pointer and never looks behind it.
    private static func mark(of display: CGDirectDisplayID) -> UnsafeMutableRawPointer? {
        UnsafeMutableRawPointer(bitPattern: UInt(display))
    }
}
