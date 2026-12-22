import CoreGraphics
import Foundation

@objc private protocol DisplayServicesClientMethods {
    @objc(registerDisplayNotificationCallbackBlock:)
    func setCallback(_ block: @escaping @Sendable @convention(block) (NSString, UInt64, AnyObject?) -> Void)
    @objc(registerNotificationForKeys:andDisplay:)
    func register(_ keys: NSArray, display: UInt64)
    @objc(unregisterNotificationForKeys:andDisplay:)
    func unregister(_ keys: NSArray, display: UInt64)
    @objc(unregisterDisplayNotificationBlock)
    func removeCallback()
}

/// Hears when a person changes the brightness of a display. The changes that follow the light
/// in the room arrive under another name, so they never get here.
@MainActor
final class BrightnessEvents {
    private static let keys: NSArray = ["DisplayServicesUserBrightness"]
    private static let selectors = [
        "registerDisplayNotificationCallbackBlock:", "registerNotificationForKeys:andDisplay:",
        "unregisterNotificationForKeys:andDisplay:", "unregisterDisplayNotificationBlock",
    ]

    private let client: any DisplayServicesClientMethods
    private let display: UInt64

    init?(display: CGDirectDisplayID, changed: @escaping @MainActor (Double) -> Void) {
        guard let object = PrivateLibrary("CoreBrightness")?.object(of: "DisplayServicesClient", with: Self.selectors) else { return nil }
        client = unsafeBitCast(object, to: (any DisplayServicesClientMethods).self)
        self.display = UInt64(display)
        client.setCallback { _, _, value in
            guard let level = (value as? NSNumber)?.doubleValue else { return }
            Task { @MainActor in changed(level) }
        }
        client.register(Self.keys, display: self.display)
    }

    func stop() {
        client.unregister(Self.keys, display: display)
        client.removeCallback()
    }
}
