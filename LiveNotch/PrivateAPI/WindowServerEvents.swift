import Foundation

/// Passes on what the window server tells its clients and AppKit keeps to itself.
@MainActor
enum WindowServerEvents {
    enum Event: UInt32 {
        /// Mission Control opens. Only up to macOS 26.
        case overviewBegan = 1204
        case spaceMade = 1327
        case spaceGone = 1328
        /// Another app or window is in front. Also comes when Mission Control opens and closes.
        case frontChanged = 1508
    }

    // Without Sendable the compiler would let the callback touch the main actor from another thread
    private typealias Callback = @convention(c) @Sendable (UInt32, UnsafeRawPointer?, Int, UnsafeMutableRawPointer?, Int32) -> Void
    private typealias Connection = @convention(c) () -> Int32
    private typealias Register = @convention(c) (Int32, Callback, UInt32, UnsafeMutableRawPointer?) -> Int32

    private static var handlers: [Event: @MainActor (UInt64) -> Void] = [:]
    private static var known: Set<Event> = []

    /// Every event has one listener, and nil lets it go.
    /// - Parameter handle: gets the Space the event is about, or zero.
    static func hear(_ event: Event, _ handle: (@MainActor (UInt64) -> Void)?) {
        handlers[event] = handle
        guard handle != nil, !known.contains(event),
              let library = PrivateLibrary("SkyLight"),
              let connection = library.function("SLSMainConnectionID", as: Connection.self),
              let register = library.function("SLSRegisterConnectionNotifyProc", as: Register.self) else { return }
        known.insert(event)
        _ = register(connection(), { number, data, length, _, _ in
            let space = length >= MemoryLayout<UInt64>.size ? data?.loadUnaligned(as: UInt64.self) ?? 0 : 0
            // It has always come on the main thread, but nobody promises that
            if Thread.isMainThread {
                MainActor.assumeIsolated { WindowServerEvents.pass(number, space) }
            } else {
                Task { @MainActor in WindowServerEvents.pass(number, space) }
            }
        }, event.rawValue, nil)
    }

    private static func pass(_ number: UInt32, _ space: UInt64) {
        if let event = Event(rawValue: number) { handlers[event]?(space) }
    }
}
