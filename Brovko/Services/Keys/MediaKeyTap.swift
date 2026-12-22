import BrovkoCore
import CoreGraphics
import Foundation
import os

/// Takes media keys before macOS sees them. One object is good for one run.
///
/// Everything happens on a thread of its own, so a busy main thread never holds the keyboard.
/// It must not stay in place without permission for a moment longer than it has to: macOS then rejects
/// every event we hand back, and all the input of the Mac waits behind it.
final class MediaKeyTap: Sendable {
    enum Ending: Sendable {
        case stopped
        /// macOS did not let us listen.
        case refused
        case accessLost
        /// We kept macOS waiting too often.
        case tooSlow
    }

    /// Everything that came through, for the key journal of the debug panel.
    struct Sighting: Sendable {
        var subtype: Int
        var data: Int
        var flags: UInt64
        var isTaken: Bool
    }

    private struct State {
        var filter = KeyFilter()
        var port: CFMachPort?
        var loop: CFRunLoop?
        var ending: Ending?
        /// Presses the owner has not dealt with yet, and since when nothing moves.
        var waiting = 0
        var waitingSince = ContinuousClock.now

        var isOwnerStuck: Bool { waiting > 0 && ContinuousClock.now - waitingSince > MediaKeyTap.patience }
    }

    // NX_SYSDEFINED and the fields of its record have no names in the SDK
    private static let systemDefined: UInt32 = 14
    private static let subtype = CGEventField(rawValue: 99)!
    private static let data = CGEventField(rawValue: 149)!
    /// The same event type also carries every click of the mouse.
    private static let mouseSubtype = 7

    /// After that the owner of the keys counts as stuck, and new presses go to macOS.
    private static let patience = Duration.seconds(1)
    private static let maximumStalls = 3
    private static let stallMemory = Duration.seconds(60)

    private let state = OSAllocatedUnfairLock(uncheckedState: State())
    private let pressed: @Sendable (MediaKeyPress) -> Void
    private let seen: (@Sendable (Sighting) -> Void)?
    private let ended: @Sendable (Ending) -> Void
    /// Only for the thread of the tap.
    private nonisolated(unsafe) var stalls: [ContinuousClock.Instant] = []

    /// All three are called on the thread of the tap and must return at once.
    init(
        pressed: @escaping @Sendable (MediaKeyPress) -> Void, seen: (@Sendable (Sighting) -> Void)? = nil,
        ended: @escaping @Sendable (Ending) -> Void
    ) {
        self.pressed = pressed
        self.seen = seen
        self.ended = ended
    }

    var claimed: Set<MediaKey> {
        get { state.withLock { $0.filter.claimed } }
        set { state.withLock { $0.filter.claimed = newValue } }
    }

    /// To be called once for every press that was handed over.
    func pressHandled() {
        state.withLock { state in
            state.waiting -= 1
            state.waitingSince = .now
        }
    }

    /// Only with the permission in hand: without it macOS answers with a question on the screen.
    func start() {
        let thread = Thread { [self] in run() }
        thread.name = "Media keys"
        thread.qualityOfService = .userInteractive
        thread.start()
    }

    /// Works from any thread. When it returns, macOS has the keys back, even if our own thread is stuck.
    func stop(_ ending: Ending = .stopped) {
        let (port, loop) = state.withLockUnchecked { state in
            if state.ending == nil { state.ending = ending }
            defer {
                state.port = nil
                state.loop = nil
            }
            return (state.port, state.loop)
        }
        if let port { Self.close(port) }
        if let loop { CFRunLoopStop(loop) }
    }

    private func run() {
        if let ending = state.withLock(\.ending) { return ended(ending) }
        // The thread keeps self alive until the end of this function, so the callback may borrow it
        guard let port = CGEvent.tapCreate(
            tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: 1 << Self.systemDefined, callback: Self.callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ), let source = CFMachPortCreateRunLoopSource(nil, port, 0) else { return ended(state.withLock(\.ending) ?? .refused) }
        let loop = CFRunLoopGetCurrent()
        CFRunLoopAddSource(loop, source, .commonModes)
        let isWanted = state.withLockUnchecked { state in
            guard state.ending == nil else { return false }
            state.port = port
            state.loop = loop
            return true
        }
        // If `stop` comes right here, the port is already invalid and the empty loop returns at once
        if isWanted { CFRunLoopRun() }
        Self.close(port)
        ended(state.withLock(\.ending) ?? .refused)
    }

    /// An invalid port alone is not enough: macOS goes on waiting for a callback that is stuck.
    private static func close(_ port: CFMachPort) {
        CGEvent.tapEnable(tap: port, enable: false)
        CFMachPortInvalidate(port)
    }

    private static let callback: CGEventTapCallBack = { _, type, event, context in
        guard let context else { return Unmanaged.passUnretained(event) }
        let tap = Unmanaged<MediaKeyTap>.fromOpaque(context).takeUnretainedValue()
        return tap.takes(type, event) ? nil : Unmanaged.passUnretained(event)
    }

    private func takes(_ type: CGEventType, _ event: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            revive()
            return false
        }
        guard type.rawValue == Self.systemDefined else { return false }
        let subtype = Int(event.getIntegerValueField(Self.subtype))
        guard subtype != Self.mouseSubtype else { return false }
        let data = Int(event.getIntegerValueField(Self.data))
        let press = MediaKeyPress(subtype: subtype, data: data, flags: event.flags.rawValue)
        let isTaken = press.map { press in
            state.withLock { state in
                guard state.filter.takes(press, isReady: !state.isOwnerStuck) else { return false }
                if state.waiting == 0 { state.waitingSince = .now }
                state.waiting += 1
                return true
            }
        } ?? false
        seen?(Sighting(subtype: subtype, data: data, flags: event.flags.rawValue, isTaken: isTaken))
        if isTaken, let press { pressed(press) }
        return isTaken
    }

    private func revive() {
        // Closing the tap brings us here too
        guard state.withLock({ $0.ending == nil }) else { return }
        // There is time to ask properly: until the tap works again, macOS does not wait for us
        guard KeyAccess.ask() == .granted else { return stop(.accessLost) }
        let now = ContinuousClock.now
        stalls = stalls.filter { now - $0 < Self.stallMemory } + [now]
        guard stalls.count <= Self.maximumStalls else { return stop(.tooSlow) }
        // Under the lock, or a `stop` in between would be undone
        state.withLockUnchecked { state in
            if let port = state.port { CGEvent.tapEnable(tap: port, enable: true) }
        }
    }
}
