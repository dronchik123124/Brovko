import OSLog

enum Log {
    static let app = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "app")
    static let island = Logger(subsystem: "io.github.dronchik123124.Brovko", category: "island")
}
