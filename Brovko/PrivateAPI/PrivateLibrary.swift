import Foundation

/// A framework without public headers. Everything in it is looked up while the app runs,
/// so whatever Apple removes switches off one feature and never keeps the app from starting.
struct PrivateLibrary {
    private let handle: UnsafeMutableRawPointer

    init?(_ name: String) {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/\(name).framework/\(name)", RTLD_LAZY) else {
            Log.app.notice("\(name, privacy: .public) is not available")
            return nil
        }
        self.handle = handle
    }

    func function<Function>(_ name: String, as type: Function.Type) -> Function? {
        guard let address = dlsym(handle, name) else {
            Log.app.notice("\(name, privacy: .public) is gone")
            return nil
        }
        return unsafeBitCast(address, to: type)
    }
}
