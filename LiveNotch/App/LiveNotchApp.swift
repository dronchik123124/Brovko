import AppKit

@main
@MainActor
enum LiveNotchApp {
    private static let delegate = AppDelegate()

    static func main() {
        KeyAccess.answerIfAsked()
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
