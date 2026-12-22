import ColorSync
import CoreGraphics
import Foundation

/// Tells whether a display currently shows a fullscreen Space. There is no public way to learn this
/// from the background, so the answer comes from SkyLight. Without it the island simply stays visible.
@MainActor
struct SpaceProbe {
    private typealias Connection = @convention(c) () -> Int32
    private typealias CurrentSpace = @convention(c) (Int32, CFString) -> UInt64
    private typealias SpaceType = @convention(c) (Int32, UInt64) -> Int32

    private static let fullscreen: Int32 = 4

    private let connection: Int32
    private let currentSpace: CurrentSpace
    private let spaceType: SpaceType

    init?() {
        guard
            let library = PrivateLibrary("SkyLight"),
            let connection = library.function("SLSMainConnectionID", as: Connection.self),
            let currentSpace = library.function("SLSManagedDisplayGetCurrentSpace", as: CurrentSpace.self),
            let spaceType = library.function("SLSSpaceGetType", as: SpaceType.self)
        else { return nil }
        self.connection = connection()
        self.currentSpace = currentSpace
        self.spaceType = spaceType
    }

    func isFullscreen(display: CGDirectDisplayID) -> Bool {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let name = CFUUIDCreateString(nil, uuid) else { return false }
        let space = currentSpace(connection, name)
        return space != 0 && spaceType(connection, space) == Self.fullscreen
    }
}
