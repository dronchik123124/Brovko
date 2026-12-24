import AppKit

/// What the app knows about itself and what a report about a mistake needs. Nothing here tells whose Mac it is.
@MainActor
enum AppInfo {
    static let version = value("CFBundleShortVersionString")
    static let build = value("CFBundleVersion")
    static let copyright = value("NSHumanReadableCopyright")

    /// Always in English, because it is meant for an issue on GitHub.
    static func details(language: String) -> String {
        let displays = NSScreen.screens.map { screen in
            let size = "\(Int(screen.frame.width))x\(Int(screen.frame.height))"
            guard let housing = screen.metrics.cameraHousing else { return size }
            return size + " with a notch \(Int(housing.width))x\(Int(housing.height))"
        }
        return """
        Live Notch \(version) (\(build))
        macOS \(system)
        \(model), \(processor)
        Displays: \(displays.joined(separator: ", "))
        Language: \(language)
        """
    }

    private static func value(_ key: String) -> String { Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "" }

    private static var processor: String {
        var isTranslated: Int32 = 0
        var size = MemoryLayout<Int32>.size
        sysctlbyname("sysctl.proc_translated", &isTranslated, &size, nil, 0)
        #if arch(arm64)
        return "Apple Silicon"
        #else
        return isTranslated == 1 ? "Apple Silicon through Rosetta" : "Intel"
        #endif
    }

    /// The ready description from macOS comes in the language of the Mac.
    private static var system: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let numbers = [version.majorVersion, version.minorVersion, version.patchVersion].map(String.init).joined(separator: ".")
        return numbers + (text("kern.osversion").map { " (\($0))" } ?? "")
    }

    private static var model: String { text("hw.model") ?? "Mac" }

    private static func text(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var bytes = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return nil }
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }
}
