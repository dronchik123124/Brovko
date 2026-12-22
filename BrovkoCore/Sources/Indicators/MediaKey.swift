/// A key that changes something the island has an indicator for. The numbers come from ev_keymap.h.
public enum MediaKey: Int, CaseIterable, Sendable {
    case volumeUp = 0
    case volumeDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case mute = 7

    public var kind: HUD.Kind {
        switch self {
        case .volumeUp, .volumeDown, .mute: .volume
        case .brightnessUp, .brightnessDown: .brightness
        }
    }
}

/// One press, repeat or release of such a key.
public struct MediaKeyPress: Equatable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: UInt64

        public init(rawValue: UInt64) { self.rawValue = rawValue }

        // The same bits as in CGEventFlags and NSEvent.ModifierFlags
        public static let shift = Modifiers(rawValue: 1 << 17)
        public static let control = Modifiers(rawValue: 1 << 18)
        public static let option = Modifiers(rawValue: 1 << 19)
        public static let command = Modifiers(rawValue: 1 << 20)
        static let all: Modifiers = [.shift, .control, .option, .command]
    }

    public var key: MediaKey
    public var isDown: Bool
    public var isRepeat: Bool
    public var modifiers: Modifiers

    public init(key: MediaKey, isDown: Bool = true, isRepeat: Bool = false, modifiers: Modifiers = []) {
        self.key = key
        self.isDown = isDown
        self.isRepeat = isRepeat
        self.modifiers = modifiers
    }

    /// Reads a system-defined event. Gives nothing for all the other things that arrive the same way.
    public init?(subtype: Int, data: Int, flags: UInt64) {
        guard subtype == 8, let key = MediaKey(rawValue: data >> 16) else { return nil }
        switch data >> 8 & 0xFF {
        case 0xA: isDown = true
        case 0xB: isDown = false
        default: return nil
        }
        self.key = key
        isRepeat = data & 1 != 0
        modifiers = Modifiers(rawValue: flags).intersection(.all)
    }

    /// Option opens the settings, Control picks another display and Command mirrors it.
    /// Only the press alone, with Shift or with Option and Shift moves the level.
    public var isPlain: Bool { modifiers.isSubset(of: .shift) || isFine }
    public var isFine: Bool { modifiers == [.option, .shift] }
}

/// Decides which presses stay with us. It runs before macOS sees the key, so it only looks and never waits.
public struct KeyFilter: Equatable, Sendable {
    public var claimed: Set<MediaKey> = []
    private var held: Set<MediaKey> = []

    public init() {}

    /// - Parameter isReady: false when nobody would act on a new press for now.
    public mutating func takes(_ press: MediaKeyPress, isReady: Bool = true) -> Bool {
        guard press.isDown else { return held.remove(press.key) != nil }
        // Whoever got the first press gets the repeats too
        let isExpected = press.isRepeat ? held.contains(press.key) : isReady
        let isOurs = press.isPlain && claimed.contains(press.key) && isExpected
        if isOurs { held.insert(press.key) } else { held.remove(press.key) }
        return isOurs
    }
}
