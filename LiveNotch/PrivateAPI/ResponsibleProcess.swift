import Darwin

/// The app a helper works for. Every app with a web page plays through a `com.apple.WebKit.GPU` of its own,
/// and only this tells the one of Safari from the others.
enum ResponsibleProcess {
    private typealias Function = @convention(c) (pid_t) -> pid_t

    private static let function: Function? = {
        // Part of libSystem, which is always loaded
        guard let address = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else {
            Log.app.notice("The responsible process cannot be found out")
            return nil
        }
        return unsafeBitCast(address, to: Function.self)
    }()

    static func of(_ pid: pid_t) -> pid_t? {
        function.map { $0(pid) }.flatMap { $0 > 0 && $0 != pid ? $0 : nil }
    }
}
