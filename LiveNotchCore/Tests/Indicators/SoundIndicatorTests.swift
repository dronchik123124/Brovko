import Testing
@testable import LiveNotchCore

struct SoundIndicatorTests {
    var indicator = SoundIndicator()
    var sound = SoundState(device: 1, level: 0.5)
    var time = 0.0

    /// Presses a key and lets the device do exactly what it was told.
    @discardableResult
    private mutating func press(_ key: MediaKey, isRepeat: Bool = false, _ modifiers: MediaKeyPress.Modifiers = []) -> SoundIndicator.Order? {
        time += 1
        let order = indicator.press(MediaKeyPress(key: key, isRepeat: isRepeat, modifiers: modifiers), sound: sound, at: time)
        guard let order else { return nil }
        if let level = order.level { sound.level = level }
        if let isMuted = order.isMuted { sound.isMuted = isMuted }
        indicator.answered(.done(sound), to: order)
        return order
    }

    private mutating func refuse(_ key: MediaKey) {
        if let order = indicator.press(MediaKeyPress(key: key), sound: sound, at: time) { indicator.answered(.refused(sound), to: order) }
    }

    private mutating func change(level: Double, isMuted: Bool = false, at time: Double) -> HUD? {
        sound.level = level
        sound.isMuted = isMuted
        return indicator.changed(to: sound, at: time)
    }

    @Test mutating func aStepMovesTheLevelAndShowsIt() {
        #expect(press(.volumeUp) == SoundIndicator.Order(device: 1, level: 0.5625, hud: HUD(kind: .volume, level: 0.5625)))
        #expect(press(.volumeDown, [.option, .shift])?.level == 0.546875)
    }

    @Test mutating func theMuteKeyKeepsTheLevel() {
        #expect(press(.mute) == SoundIndicator.Order(device: 1, isMuted: true, hud: HUD(kind: .volume, level: 0.5, isMuted: true), clicks: false))
        #expect(press(.mute) == SoundIndicator.Order(device: 1, isMuted: false, hud: HUD(kind: .volume, level: 0.5)))
    }

    @Test mutating func holdingTheMuteKeyDoesNotFlicker() {
        press(.mute)
        #expect(press(.mute, isRepeat: true) == nil)
        #expect(sound.isMuted)
    }

    @Test(arguments: [MediaKey.volumeUp, .volumeDown])
    mutating func anyStepBringsTheSoundBack(key: MediaKey) {
        press(.mute)
        #expect(press(key)?.isMuted == false)
    }

    @Test mutating func theLastStepDownMutes() {
        sound.level = 0.0625
        #expect(press(.volumeDown) == SoundIndicator.Order(device: 1, level: 0, isMuted: true, hud: HUD(kind: .volume, level: 0, isMuted: true)))
        #expect(press(.volumeDown) == SoundIndicator.Order(device: 1, hud: HUD(kind: .volume, level: 0, isMuted: true, limit: .lower)))
        #expect(press(.volumeUp) == SoundIndicator.Order(device: 1, level: 0.0625, isMuted: false, hud: HUD(kind: .volume, level: 0.0625)))
    }

    @Test mutating func bringingTheSoundBackAtTheTopIsNotAPush() {
        sound.level = 1
        press(.mute)
        #expect(press(.volumeUp) == SoundIndicator.Order(device: 1, isMuted: false, hud: HUD(kind: .volume, level: 1)))
        #expect(press(.volumeUp)?.hud.limit == .upper)
    }

    @Test mutating func releasesAndOtherKeysDoNothing() {
        #expect(indicator.press(MediaKeyPress(key: .volumeUp, isDown: false), sound: sound, at: 0) == nil)
        #expect(press(.brightnessUp) == nil)
    }

    @Test mutating func aDeviceWithoutMuteKeepsItsMuteKeyWithTheSystem() {
        sound.canMute = false
        #expect(indicator.claims(sound) == [.volumeUp, .volumeDown])
        #expect(press(.mute) == nil)
        sound.level = 0.0625
        #expect(press(.volumeDown)?.isMuted == nil)
    }

    @Test mutating func whileSomebodyTalksTheMuteKeyStaysWithTheSystem() {
        #expect(change(level: 0.5, at: 100) == nil)
        sound.isMicrophoneOn = true
        #expect(indicator.changed(to: sound, at: 200) == nil)
        #expect(indicator.claims(sound) == [.volumeUp, .volumeDown])
        sound.isMicrophoneOn = false
        #expect(indicator.changed(to: sound, at: 300) == nil)
        #expect(indicator.claims(sound).contains(.mute))
    }

    @Test mutating func aDeviceThatCannotBeChangedKeepsAllKeysWithTheSystem() {
        #expect(indicator.claims(nil).isEmpty)
        #expect(indicator.claims(sound) == [.volumeUp, .volumeDown, .mute])
    }

    @Test mutating func aStubbornDeviceGetsItsKeysBackUntilAnotherOneComes() {
        refuse(.volumeUp)
        #expect(indicator.claims(sound).isEmpty)
        sound.device = 2
        _ = indicator.changed(to: sound, at: 0)
        #expect(!indicator.claims(sound).isEmpty)
    }

    @Test mutating func afterARefusalOnlyTheDeviceIsBelieved() {
        _ = change(level: 0.5, at: 0)
        refuse(.volumeUp)
        // macOS has the key again and really gets there
        #expect(change(level: 0.5625, at: 5) == HUD(kind: .volume, level: 0.5625))
    }

    @Test mutating func anAnswerFromTheOldDeviceSaysNothingAboutTheNewOne() throws {
        let pressed = indicator.press(MediaKeyPress(key: .volumeUp), sound: sound, at: 0)
        let order = try #require(pressed)
        #expect(order.device == 1)
        sound.device = 2
        _ = indicator.changed(to: sound, at: 0.1)
        indicator.answered(.late, to: order)
        #expect(indicator.claims(sound).count == 3)
        #expect(press(.volumeUp)?.device == 2)
    }

    @Test mutating func aMuteKeyWithoutAnEffectGoesBackToTheSystem() {
        func ignored(_ time: Double) {
            if let order = indicator.press(MediaKeyPress(key: .mute), sound: sound, at: time) {
                indicator.answered(.done(sound), to: order)
            }
        }
        // Pressing twice in a hurry proves nothing, a slow device needs its time
        for time in [1, 1.1, 1.2, 5] { ignored(time) }
        #expect(indicator.claims(sound).contains(.mute))
        ignored(10)
        #expect(indicator.claims(sound) == [.volumeUp, .volumeDown])
        indicator.forget()
        #expect(indicator.claims(sound).contains(.mute))
    }

    @Test mutating func aMuteThatWorksLateIsFineToo() {
        for time in stride(from: 1.0, to: 20, by: 2) {
            guard let order = indicator.press(MediaKeyPress(key: .mute), sound: sound, at: time) else { continue }
            indicator.answered(.done(sound), to: order)
            sound.isMuted.toggle()
            _ = indicator.changed(to: sound, at: time + 1)
        }
        #expect(indicator.claims(sound).contains(.mute))
    }

    @Test mutating func aSlowMuteDoesNotFlicker() {
        _ = change(level: 0.5, at: 0)
        _ = indicator.press(MediaKeyPress(key: .mute), sound: sound, at: 10)
        #expect(change(level: 0.5, at: 10.1) == nil)
        #expect(change(level: 0.5, isMuted: true, at: 10.3) == nil)
        #expect(change(level: 0.5, at: 20) == HUD(kind: .volume, level: 0.5))
    }

    @Test mutating func aDeviceWithItsOwnStepsShowsOneNumber() throws {
        _ = change(level: 0.5, at: 0)
        let pressed = indicator.press(MediaKeyPress(key: .volumeUp), sound: sound, at: 5)
        let order = try #require(pressed)
        sound.level = 0.6
        indicator.answered(.done(sound), to: order)
        #expect(order.hud.level == 0.5625)
        #expect(indicator.changed(to: sound, at: 10) == nil)
        #expect(change(level: 0.5, at: 20)?.level == 0.5)
    }

    @Test mutating func theSameDeviceComingBackGetsAnotherChance() {
        refuse(.volumeUp)
        _ = indicator.changed(to: nil, at: 0)
        _ = indicator.changed(to: sound, at: 5)
        #expect(!indicator.claims(sound).isEmpty)
    }

    @Test mutating func changesMadeByOthersAreShown() {
        #expect(change(level: 0.5, at: 0) == nil)
        #expect(change(level: 0.7, at: 5) == HUD(kind: .volume, level: 0.7))
        #expect(change(level: 0.7, isMuted: true, at: 6) == HUD(kind: .volume, level: 0.7, isMuted: true))
        #expect(change(level: 0.7, isMuted: true, at: 7) == nil)
    }

    @Test mutating func theDeviceRepeatingOurOwnChangeIsNotNews() {
        _ = change(level: 0.5, at: 0)
        press(.volumeUp)
        #expect(indicator.changed(to: sound, at: 5) == nil)
        press(.mute)
        #expect(indicator.changed(to: sound, at: 6) == nil)
    }

    @Test mutating func theMuteKeyDoesNotBringBackAnOldLevel() {
        press(.volumeUp)
        sound.level = 0.3
        #expect(press(.mute)?.hud.level == 0.3)
        #expect(press(.volumeUp)?.level == 0.3125)
    }

    @Test mutating func tinyChangesAddUp() {
        _ = change(level: 0.5, at: 0)
        #expect(change(level: 0.501, at: 5) == nil)
        #expect(change(level: 0.502, at: 5.1) != nil)
    }

    @Test mutating func anotherDeviceBringsItsOwnLevelQuietly() {
        _ = change(level: 0.5, at: 0)
        sound.device = 2
        sound.output = .airPods
        #expect(change(level: 0.2, at: 5) == nil)
        #expect(change(level: 0.3, at: 5.5) == nil)
        #expect(change(level: 0.4, at: 6.1) == HUD(kind: .volume, level: 0.4, output: .airPods))
    }

    @Test mutating func headphonesOnTheSameDeviceAreAnotherPlaceToo() {
        _ = change(level: 0.5, at: 0)
        sound.output = .headphones
        #expect(change(level: 0.2, at: 5) == nil)
    }

    @Test mutating func theFirstSecondsAreQuietButAKeyIsAlwaysAnswered() {
        indicator.hush(from: 0)
        _ = change(level: 0.5, at: 0)
        #expect(change(level: 0.7, at: 2.9) == nil)
        #expect(press(.volumeUp)?.hud.level == 0.75)
        #expect(change(level: 0.3, at: 3.1) != nil)
    }
}

struct LightIndicatorTests {
    var indicator = LightIndicator()

    @Test mutating func aStepMovesTheLevelAndShowsIt() {
        let press = MediaKeyPress(key: .brightnessUp)
        #expect(indicator.press(press, level: 0.5, at: 0) == LightIndicator.Order(level: 0.5625, hud: HUD(kind: .brightness, level: 0.5625)))
        #expect(indicator.press(press, level: 1, at: 1) == LightIndicator.Order(hud: HUD(kind: .brightness, level: 1, limit: .upper)))
        #expect(indicator.press(MediaKeyPress(key: .volumeUp), level: 0.5, at: 2) == nil)
        #expect(indicator.press(MediaKeyPress(key: .brightnessUp, isDown: false), level: 0.5, at: 2) == nil)
    }

    @Test mutating func withoutADisplayTheKeysBelongToTheSystem() {
        #expect(indicator.claims(nil).isEmpty)
        #expect(indicator.claims(0.5) == [.brightnessUp, .brightnessDown])
        indicator.answered(nil)
        #expect(indicator.claims(0.5).isEmpty)
        indicator.forget()
        #expect(!indicator.claims(0.5).isEmpty)
    }

    @Test mutating func aChangeMadeByAPersonIsShownOnce() {
        #expect(indicator.changedByPerson(to: 0.4, at: 0) == HUD(kind: .brightness, level: 0.4))
        #expect(indicator.changedByPerson(to: 0.4, at: 0.1) == nil)
        _ = indicator.press(MediaKeyPress(key: .brightnessUp), level: 0.4, at: 0.15)
        #expect(indicator.changedByPerson(to: 0.4375, at: 0.2) == nil)
    }

    @Test mutating func returningToTheLastLevelIsNewsAgain() {
        #expect(indicator.changedByPerson(to: 0.5, at: 10) != nil)
        // In between the light in the room took it down, and nobody told us
        #expect(indicator.changedByPerson(to: 0.5, at: 3600) == HUD(kind: .brightness, level: 0.5))
    }

    @Test mutating func aDisplayWithItsOwnStepsShowsOneNumber() {
        _ = indicator.press(MediaKeyPress(key: .brightnessUp), level: 0.5, at: 0)
        indicator.answered(0.5627)
        #expect(indicator.changedByPerson(to: 0.5627, at: 0.45) == nil)
    }

    @Test mutating func itIsQuietRightAfterTheLaunch() {
        indicator.hush(from: 0)
        #expect(indicator.changedByPerson(to: 0.4, at: 1) == nil)
        #expect(indicator.changedByPerson(to: 0.5, at: 3) != nil)
    }
}

struct KeyboardLightIndicatorTests {
    var indicator = KeyboardLightIndicator()

    private mutating func change(_ level: Double, isAutomatic: Bool = false, isDimmed: Bool = false, isSuppressed: Bool = false, at time: Double) -> HUD? {
        indicator.changed(to: level, isAutomatic: isAutomatic, isDimmed: isDimmed, isSuppressed: isSuppressed, at: time)
    }

    @Test mutating func aChangeIsShownAndTheFirstReadingIsNot() {
        #expect(change(0.5, at: 0) == nil)
        #expect(change(0.6, at: 1) == HUD(kind: .keyboardLight, level: 0.6))
        #expect(change(0.6, at: 2) == nil)
    }

    @Test mutating func automaticChangesAreNotShown() {
        _ = change(0.5, at: 0)
        #expect(change(0.6, isAutomatic: true, at: 1) == nil)
        #expect(change(0.6, at: 2) == nil)
    }

    @Test mutating func theLightGoingOutWhileNobodyTypesIsNotAChange() {
        _ = change(0.5, at: 0)
        #expect(change(0, isDimmed: true, at: 1) == nil)
        #expect(change(0.5, at: 2) == nil)
    }

    @Test mutating func aClosedLidIsNotAChangeButTheLastStepIs() {
        _ = change(0.5, at: 0)
        #expect(change(0, isSuppressed: true, at: 1) == nil)
        #expect(change(0.5, at: 2) == nil)
        _ = change(0.0625, at: 3)
        #expect(change(0, isSuppressed: true, at: 4) == HUD(kind: .keyboardLight, level: 0))
    }

    @Test mutating func itIsQuietRightAfterTheLaunch() {
        indicator.hush(from: 0)
        _ = change(0.5, at: 0)
        #expect(change(0.6, at: 1) == nil)
    }
}
