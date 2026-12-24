import AppKit

/// A Space of our own. It stays where it is while macOS slides the desktops, and high enough it is even above
/// the lock screen. There is no public way to make one.
/// On macOS 27 these calls no longer answer 0 when they work, so the only proof is to look at the screen.
@MainActor
final class OwnSpace {
    private struct Calls {
        typealias Connection = @convention(c) () -> Int32
        typealias Create = @convention(c) (Int32, Int32, CFDictionary?) -> UInt64
        typealias Destroy = @convention(c) (Int32, UInt64) -> Int32
        typealias SetLevel = @convention(c) (Int32, UInt64, Int32) -> Int32
        typealias Spaces = @convention(c) (Int32, CFArray) -> Int32
        typealias Move = @convention(c) (Int32, UInt64, CFArray, Int32) -> Int32

        let connection: Connection
        let create: Create
        let destroy: Destroy
        let setLevel: SetLevel
        let show: Spaces
        let hide: Spaces
        let move: Move

        init?() {
            guard
                let library = PrivateLibrary("SkyLight"),
                let connection = library.function("SLSMainConnectionID", as: Connection.self),
                let create = library.function("SLSSpaceCreate", as: Create.self),
                let destroy = library.function("SLSSpaceDestroy", as: Destroy.self),
                let setLevel = library.function("SLSSpaceSetAbsoluteLevel", as: SetLevel.self),
                let show = library.function("SLSShowSpaces", as: Spaces.self),
                let hide = library.function("SLSHideSpaces", as: Spaces.self),
                let move = library.function("SLSSpaceAddWindowsAndRemoveFromSpaces", as: Move.self)
            else { return nil }
            self.connection = connection
            self.create = create
            self.destroy = destroy
            self.setLevel = setLevel
            self.show = show
            self.hide = hide
            self.move = move
        }
    }

    /// The lock screen is at 300 and its notifications are at 400.
    static let aboveTheLockScreen: Int32 = 400
    /// Any other value makes macOS draw the icons of the desktop in the new Space.
    private static let plain: Int32 = 1
    /// Takes the window out of the Spaces of every kind it was in.
    private static let everyKind: Int32 = 7

    private static let calls = Calls()

    private let calls: Calls
    let id: UInt64

    /// Numbers from 1000 on are taken for 0 without a word.
    var level: Int32 {
        didSet { if level != oldValue { _ = calls.setLevel(calls.connection(), id, level) } }
    }

    init?(level: Int32) {
        guard let calls = Self.calls else { return nil }
        let id = calls.create(calls.connection(), Self.plain, nil)
        guard id != 0 else { return nil }
        self.calls = calls
        self.id = id
        self.level = level
        let answers = [
            calls.setLevel(calls.connection(), id, level), calls.show(calls.connection(), [NSNumber(value: id)] as CFArray),
        ]
        Log.app.notice("Space \(id) is made at \(level), answers \(answers, privacy: .public)")
    }

    /// The window has to be on screen already, AppKit puts it into a usual Space when it comes in.
    func take(_ window: NSWindow) {
        _ = calls.move(calls.connection(), id, [NSNumber(value: window.windowNumber)] as CFArray, Self.everyKind)
    }

    /// Nothing may stay above the desktop, so the Space goes too and not only the window.
    func close() {
        let answers = [
            calls.hide(calls.connection(), [NSNumber(value: id)] as CFArray), calls.destroy(calls.connection(), id),
        ]
        Log.app.notice("Space \(self.id) is gone, answers \(answers, privacy: .public)")
    }
}
