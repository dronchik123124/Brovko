import Foundation

@objc private protocol KeyboardBrightnessClientMethods {
    @objc(copyKeyboardBacklightIDs) func keyboards() -> NSArray?
    @objc(isKeyboardBuiltIn:) func isBuiltIn(_ keyboard: UInt64) -> Bool
    @objc(brightnessForKeyboard:) func brightness(_ keyboard: UInt64) -> Float
    @objc(isAutoBrightnessEnabledForKeyboard:) func isAutomatic(_ keyboard: UInt64) -> Bool
    @objc(isBacklightDimmedOnKeyboard:) func isDimmed(_ keyboard: UInt64) -> Bool
    @objc(registerNotificationForKeys:keyboardID:block:)
    func register(_ keys: NSArray, keyboard: UInt64, block: @escaping @Sendable @convention(block) (NSString, AnyObject?, UInt64) -> Void)
    @objc(unregisterKeyboardNotificationBlock) func unregister()
}

/// The light under the keys of the built-in keyboard. This class only watches.
@MainActor
final class KeyboardLight {
    private static let keys: NSArray = ["KeyboardBacklightBrightness"]
    private static let selectors = [
        "copyKeyboardBacklightIDs", "isKeyboardBuiltIn:", "brightnessForKeyboard:",
        "isAutoBrightnessEnabledForKeyboard:", "isBacklightDimmedOnKeyboard:",
        "registerNotificationForKeys:keyboardID:block:", "unregisterKeyboardNotificationBlock",
    ]

    private let client: any KeyboardBrightnessClientMethods
    private let keyboard: UInt64

    init?() {
        guard let object = PrivateLibrary("CoreBrightness")?.object(of: "KeyboardBrightnessClient", with: Self.selectors) else { return nil }
        client = unsafeBitCast(object, to: (any KeyboardBrightnessClientMethods).self)
        let all = client.keyboards() as? [NSNumber] ?? []
        guard let keyboard = all.map(\.uint64Value).first(where: client.isBuiltIn) else { return nil }
        self.keyboard = keyboard
    }

    var level: Double { Double(client.brightness(keyboard)) }
    /// macOS follows the light in the room.
    var isAutomatic: Bool { client.isAutomatic(keyboard) }
    /// macOS turned the light down because nobody types.
    var isDimmed: Bool { client.isDimmed(keyboard) }

    func watch(_ changed: @escaping @MainActor () -> Void) {
        client.register(Self.keys, keyboard: keyboard) { _, _, _ in
            Task { @MainActor in changed() }
        }
    }

    func stopWatching() { client.unregister() }
}
