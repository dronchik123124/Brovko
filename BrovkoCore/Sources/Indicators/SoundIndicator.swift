/// What the output device says about itself. A device whose level macOS cannot change has no state at all.
public struct SoundState: Equatable, Sendable {
    /// Only tells one device from another.
    public var device: UInt32
    public var output: SoundOutput
    public var level: Double
    public var isMuted: Bool
    public var canMute: Bool
    /// Somebody is probably talking right now.
    public var isMicrophoneOn: Bool

    public init(
        device: UInt32, output: SoundOutput = .speaker, level: Double, isMuted: Bool = false, canMute: Bool = true,
        isMicrophoneOn: Bool = false
    ) {
        self.device = device
        self.output = output
        self.level = level
        self.isMuted = isMuted
        self.canMute = canMute
        self.isMicrophoneOn = isMicrophoneOn
    }
}

/// What came out of an order.
public enum SoundAnswer: Equatable, Sendable {
    case done(SoundState)
    /// The device reported an error.
    case refused(SoundState?)
    /// By then the sound went to another device, and nothing was changed there.
    case late

    public var isDone: Bool { if case .done = self { true } else { false } }
}

/// Decides what a volume key does and which changes made by others are worth showing.
public struct SoundIndicator: Equatable, Sendable {
    /// What to tell the device, and what to show without waiting for its answer.
    public struct Order: Equatable, Sendable {
        /// The only device this is meant for. The same level can be far too loud in headphones.
        public var device: UInt32
        public var level: Double?
        public var isMuted: Bool?
        public var hud: HUD
        /// Whether macOS would play its short sound now.
        public var clicks = true
    }

    /// Smaller changes come from devices that round, not from people.
    static let smallestChange = 0.002
    /// How many times the mute key may do nothing before macOS gets it back.
    static let mutePatience = 2

    private struct MuteRequest: Equatable, Sendable {
        var isMuted: Bool
        var time: Double
    }

    private var keeper = LevelKeeper()
    /// Only while the device has not done it.
    private var muteRequest: MuteRequest?
    private var muteMisses = 0
    private var known: SoundState?
    private var quiet = QuietTime()

    public init() {}

    /// The keys that are safe to take from macOS. The others would do nothing in our hands.
    public func claims(_ sound: SoundState?) -> Set<MediaKey> {
        guard let sound, keeper.isObeyed else { return [] }
        // In a call macOS can turn off the microphone with the mute key. We cannot,
        // and nobody should believe that they are not heard when they are.
        let takesMute = sound.canMute && !sound.isMicrophoneOn && muteMisses < Self.mutePatience
        return takesMute ? [.volumeUp, .volumeDown, .mute] : [.volumeUp, .volumeDown]
    }

    public mutating func press(_ press: MediaKeyPress, sound: SoundState, at time: Double) -> Order? {
        guard press.isDown else { return nil }
        meet(sound)
        let order: Order
        switch press.key {
        case .mute:
            guard sound.canMute, !press.isRepeat else { return nil }
            if let muteRequest, time - muteRequest.time >= LevelKeeper.settleTime { muteMisses += 1 }
            muteRequest = MuteRequest(isMuted: !sound.isMuted, time: time)
            order = Order(
                device: sound.device, isMuted: !sound.isMuted,
                hud: hud(level: keeper.level(for: sound.level, at: time), isMuted: !sound.isMuted, sound),
                clicks: sound.isMuted
            )
        case .volumeUp, .volumeDown:
            let step = keeper.press(up: press.key == .volumeUp, isFine: press.isFine, reading: sound.level, at: time)
            // As in macOS, any step brings the sound back, and the last one down takes it away
            let isMuted = sound.canMute ? step.level == 0 : sound.isMuted
            let changesMute = isMuted != sound.isMuted
            order = Order(
                device: sound.device, level: step.limit == nil ? step.level : nil,
                isMuted: changesMute ? isMuted : nil,
                hud: hud(level: step.level, isMuted: isMuted, sound, limit: changesMute ? nil : step.limit)
            )
        case .brightnessUp, .brightnessDown:
            return nil
        }
        var expected = sound
        expected.level = order.hud.level
        expected.isMuted = order.hud.isMuted
        known = expected
        return order
    }

    public mutating func answered(_ answer: SoundAnswer, to order: Order) {
        switch answer {
        case .late:
            return
        case .refused(let sound):
            keeper.answered(nil)
            known = sound
        case .done(let sound):
            noticeMute(sound)
            // The level after an order that did not touch it says nothing about how the device follows
            if order.level != nil { keeper.answered(sound.level) }
            if !keeper.isObeyed { known = sound }
        }
    }

    private mutating func noticeMute(_ sound: SoundState) {
        guard muteRequest?.isMuted == sound.isMuted else { return }
        muteRequest = nil
        muteMisses = 0
    }

    /// Tells what to show when the device reports a change, whoever made it.
    public mutating func changed(to sound: SoundState?, at time: Double) -> HUD? {
        guard let sound else {
            known = nil
            return nil
        }
        // Another device brings its own level along, and nobody turned anything
        if meet(sound) { quiet.extend(from: time, by: QuietTime.afterSwitch) }
        noticeMute(sound)
        keeper.noticed(sound.level, at: time)
        var view = sound
        view.level = keeper.level(for: sound.level, at: time)
        // A slow device still says how it was before the key
        if let muteRequest, time - muteRequest.time < LevelKeeper.settleTime { view.isMuted = muteRequest.isMuted }
        defer { known = view }
        guard let known, !quiet.contains(time) else { return nil }
        guard abs(view.level - known.level) >= Self.smallestChange || view.isMuted != known.isMuted else {
            // A slow fade made of tiny steps still adds up to something
            view.level = known.level
            return nil
        }
        return hud(level: view.level, isMuted: view.isMuted, sound)
    }

    /// Nothing that changes by itself is shown for a while: after the launch or when the Mac wakes up.
    public mutating func hush(from time: Double, for seconds: Double = QuietTime.afterStart) {
        quiet.extend(from: time, by: seconds)
    }

    /// A device that did not listen gets another chance, for example after the Mac woke up.
    public mutating func forget() {
        keeper.forget()
        muteRequest = nil
        muteMisses = 0
    }

    /// Returns true when the sound goes somewhere else than before.
    @discardableResult
    private mutating func meet(_ sound: SoundState) -> Bool {
        guard known?.device != sound.device || known?.output != sound.output else { return false }
        forget()
        known = nil
        return true
    }

    private func hud(level: Double, isMuted: Bool, _ sound: SoundState, limit: HUD.Limit? = nil) -> HUD {
        HUD(kind: .volume, level: level, isMuted: isMuted, output: sound.output, limit: limit)
    }
}
