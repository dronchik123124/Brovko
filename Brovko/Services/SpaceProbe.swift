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
            let library = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
            let connection = dlsym(library, "SLSMainConnectionID"),
            let currentSpace = dlsym(library, "SLSManagedDisplayGetCurrentSpace"),
            let spaceType = dlsym(library, "SLSSpaceGetType")
        else {
            Log.island.notice("SkyLight is not available, fullscreen Spaces will not be noticed")
            return nil
        }
        self.connection = unsafeBitCast(connection, to: Connection.self)()
        self.currentSpace = unsafeBitCast(currentSpace, to: CurrentSpace.self)
        self.spaceType = unsafeBitCast(spaceType, to: SpaceType.self)
    }

    func isFullscreen(display: CGDirectDisplayID) -> Bool {
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(display)?.takeRetainedValue(),
              let name = CFUUIDCreateString(nil, uuid) else { return false }
        let space = currentSpace(connection, name)
        return space != 0 && spaceType(connection, space) == Self.fullscreen
    }
}
