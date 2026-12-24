import AppKit
import LiveNotchCore

/// Finds the app whose window a session runs in: a terminal, an editor or the desktop app.
@MainActor
enum SessionOwner {
    static func app(of session: AgentSession) -> URL? {
        if let process = session.process, let app = parentApp(of: process) { return app }
        // tmux and screen run apart from the terminal, but remember where they were started
        if let app = session.app, let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { return place }
        let known = session.terminal.flatMap { terminals[$0] }
        return known.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
    }

    /// The names that terminals give themselves in TERM_PROGRAM.
    private static let terminals = [
        "Apple_Terminal": "com.apple.Terminal",
        "iTerm.app": "com.googlecode.iterm2",
        "ghostty": "com.mitchellh.ghostty",
        "WezTerm": "com.github.wez.wezterm",
        "WarpTerminal": "dev.warp.Warp-Stable",
        "vscode": "com.microsoft.VSCode",
    ]

    private static func parentApp(of process: Int32) -> URL? {
        var process = process
        // A chain of parents is short, the limit only guards against a loop
        for _ in 0..<32 {
            guard process > 1 else { return nil }
            if let app = NSRunningApplication(processIdentifier: process), app.activationPolicy == .regular { return app.bundleURL }
            guard let parent = parent(of: process), parent != process else { return nil }
            process = parent
        }
        return nil
    }

    /// Works for the processes of root too, and `login` between a terminal and its shell is one of them.
    private static func parent(of process: Int32) -> Int32? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var name = [CTL_KERN, KERN_PROC, KERN_PROC_PID, process]
        guard sysctl(&name, UInt32(name.count), &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }
}
