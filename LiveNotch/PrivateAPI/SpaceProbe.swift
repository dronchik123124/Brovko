import ColorSync
import CoreGraphics
import Foundation

/// Tells what a Space is, and which one a display currently shows. There is no public way to learn
/// this from the background, so the answer comes from SkyLight. Without it the island simply stays visible.
@MainActor
struct SpaceProbe {
    private typealias Connection = @convention(c) () -> Int32
    private typealias CurrentSpace = @convention(c) (Int32, CFString) -> UInt64
    private typealias SpaceNumber = @convention(c) (Int32, UInt64) -> Int32
    private typealias SpaceName = @convention(c) (Int32, UInt64) -> Unmanaged<CFString>?

    private static let fullscreen: Int32 = 4

    private let connection: Int32
    private let currentSpace: CurrentSpace
    private let spaceType: SpaceNumber
    private let spaceLevel: SpaceNumber?
    private let spaceName: SpaceName?

    init?() {
        guard
            let library = PrivateLibrary("SkyLight"),
            let connection = library.function("SLSMainConnectionID", as: Connection.self),
            let currentSpace = library.function("SLSManagedDisplayGetCurrentSpace", as: CurrentSpace.self),
            let spaceType = library.function("SLSSpaceGetType", as: SpaceNumber.self)
        else { return nil }
        self.connection = connection()
        self.currentSpace = currentSpace
        self.spaceType = spaceType
        spaceLevel = library.function("SLSSpaceGetAbsoluteLevel", as: SpaceNumber.self)
        spaceName = library.function("SLSSpaceCopyName", as: SpaceName.self)
    }

    func kind(of space: UInt64) -> Int32 { spaceType(connection, space) }

    /// Zero, as for a usual desktop, when this macOS does not tell.
    func level(of space: UInt64) -> Int32 { spaceLevel?(connection, space) ?? 0 }

    func name(of space: UInt64) -> String { spaceName?(connection, space)?.takeRetainedValue() as String? ?? "" }

    func isFullscreen(_ space: UInt64) -> Bool { space != 0 && kind(of: space) == Self.fullscreen }

    /// Zero when this macOS does not tell.
    func current(on display: CGDirectDisplayID) -> UInt64 {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let name = CFUUIDCreateString(nil, uuid) else { return 0 }
        return currentSpace(connection, name)
    }
}
