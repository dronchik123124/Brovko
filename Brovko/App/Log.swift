import OSLog

enum Log {
    static let app = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "app")
    static let island = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "island")
    static let media = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "media")
    static let calendar = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "calendar")
    static let notices = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "notices")
    static let agents = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "agentSessions")
    static let lockScreen = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "lockScreen")
}
