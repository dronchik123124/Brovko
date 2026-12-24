import Foundation
import IOKit.ps

/// The batteries of headphones, keyboards and mice. The public list of power sources leaves them out.
/// macOS keeps it up to date by itself, so asking for it sends nothing over Bluetooth.
enum AccessoryBatteries {
    private typealias Function = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?

    /// Everything, the way `pmset -g accps` asks for it.
    private static let everything: Int32 = 0
    /// Posted by the same part of macOS that keeps the list.
    static let changes = ["attach", "source", "timeremaining"].map { "com.apple.system.accpowersources.\($0)" }

    private static let function: Function? = {
        guard let address = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "IOPSCopyPowerSourcesByType") else {
            Log.notices.notice("The batteries of accessories cannot be found out")
            return nil
        }
        return unsafeBitCast(address, to: Function.self)
    }()

    static var all: [[String: Any]] {
        function?(everything).map { PowerSources.descriptions(in: $0.takeRetainedValue()) } ?? []
    }
}
