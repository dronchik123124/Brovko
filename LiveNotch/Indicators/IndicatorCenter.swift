import AppKit
import LiveNotchCore

/// Connects the keys, the devices and the island: hears a key or a change, asks the logic what it means and shows the answer.
@MainActor
final class IndicatorCenter {
    private let settings: AppSettings
    private let keys: MediaKeys
    private let show: @MainActor (HUD, Double) -> Void
    private let sound: any SoundControl
    private let light: any LightControl
    private let keyboard = KeyboardLight()
    private let click = VolumeClick()

    private var soundIndicator = SoundIndicator()
    private var lightIndicator = LightIndicator()
    private var keyboardIndicator = KeyboardLightIndicator()

    private var screens: ScreenWatcher?
    private var update: ObservedUpdate<Wanted>?
    private var wanted: Wanted

    private struct Wanted {
        var volume: IndicatorSettings
        var brightness: IndicatorSettings
        var hasKeyboardLight: Bool
        var pushesAtTheLimit: Bool
        var isPaused: Bool

        @MainActor init(_ settings: AppSettings) {
            let preferences = settings.preferences
            volume = preferences.volume
            brightness = preferences.brightness
            hasKeyboardLight = preferences.keyboardLight
            pushesAtTheLimit = preferences.pushesAtTheLimit
            isPaused = settings.isPaused
        }

        func replaces(_ kind: HUD.Kind) -> Bool {
            let indicator = kind == .volume ? volume : brightness
            return !isPaused && indicator.isOn && indicator.replacesSystem
        }
    }

    init(
        settings: AppSettings, keys: MediaKeys, sound: any SoundControl = SystemSound(), light: any LightControl = ScreenLight(),
        show: @escaping @MainActor (HUD, Double) -> Void
    ) {
        self.settings = settings
        self.keys = keys
        self.sound = sound
        self.light = light
        self.show = show
        wanted = Wanted(settings)
    }

    func start() {
        hush()
        keys.pressed = { [unowned self] press in handle(press) }
        sound.changed = { [unowned self] in soundChanged() }
        light.changedByPerson = { [unowned self] level in
            present(lightIndicator.changedByPerson(to: level, at: now))
        }
        keyboardChanged()
        keyboard?.watch { [weak self] in self?.keyboardChanged() }
        screens = ScreenWatcher(vanished: { [unowned self] in hush() }, changed: { [unowned self] in screensChanged() })
        update = ObservedUpdate { [settings] in Wanted(settings) } apply: { [unowned self] wanted in
            self.wanted = wanted
            claimKeys()
        }
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    /// While the Mac starts or wakes up, everything changes by itself.
    private func hush() {
        soundIndicator.hush(from: now)
        lightIndicator.hush(from: now)
        keyboardIndicator.hush(from: now)
    }

    private func claimKeys() {
        var claimed: Set<MediaKey> = []
        if wanted.replaces(.volume) { claimed.formUnion(soundIndicator.claims(sound.state)) }
        if wanted.replaces(.brightness) { claimed.formUnion(lightIndicator.claims(light.level)) }
        keys.take(claimed, isReplacing: wanted.replaces(.volume) || wanted.replaces(.brightness))
    }

    private func handle(_ press: MediaKeyPress) {
        switch press.key.kind {
        case .volume: turnSound(press)
        case .brightness: turnLight(press)
        case .keyboardLight: break
        }
    }

    private func turnSound(_ press: MediaKeyPress) {
        guard let state = sound.state, let order = soundIndicator.press(press, sound: state, at: now) else { return }
        present(order.hud)
        sound.apply(order) { [weak self] answer in
            guard let self else { return }
            soundIndicator.answered(answer, to: order)
            if order.clicks, answer.isDone { click.play(isInverted: press.modifiers == .shift) }
            claimKeys()
        }
    }

    private func turnLight(_ press: MediaKeyPress) {
        guard let level = light.level, let order = lightIndicator.press(press, level: level, at: now) else { return }
        present(order.hud)
        if let level = order.level { lightIndicator.answered(light.move(to: level)) }
        claimKeys()
    }

    private func soundChanged() {
        present(soundIndicator.changed(to: sound.state, at: now))
        claimKeys()
    }

    private func keyboardChanged() {
        guard let keyboard else { return }
        present(keyboardIndicator.changed(
            to: keyboard.level, isAutomatic: keyboard.isAutomatic, isDimmed: keyboard.isDimmed, isSuppressed: keyboard.isSuppressed, at: now
        ))
    }

    private func screensChanged() {
        light.refresh()
        lightIndicator.forget()
        soundIndicator.forget()
        claimKeys()
    }

    private func present(_ hud: HUD?) {
        guard var hud, !wanted.isPaused else { return }
        let look: IndicatorSettings
        switch hud.kind {
        case .volume:
            guard wanted.volume.isOn else { return }
            look = wanted.volume
        case .brightness:
            guard wanted.brightness.isOn else { return }
            look = wanted.brightness
        case .keyboardLight:
            guard wanted.hasKeyboardLight else { return }
            look = wanted.brightness
        }
        if !wanted.pushesAtTheLimit { hud.limit = nil }
        show(hud, look.duration)
    }
}
