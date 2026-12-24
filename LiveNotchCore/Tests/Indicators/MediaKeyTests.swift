import Testing
@testable import LiveNotchCore

struct MediaKeyTests {
    /// The number macOS packs a key press into: the key in the upper half, then its state, then the repeat bit.
    static func data(_ key: Int, down: Bool = true, isRepeat: Bool = false) -> Int {
        key << 16 | (down ? 0xA : 0xB) << 8 | (isRepeat ? 1 : 0)
    }

    static func press(_ key: MediaKey, down: Bool = true, isRepeat: Bool = false, _ modifiers: MediaKeyPress.Modifiers = []) -> MediaKeyPress {
        MediaKeyPress(key: key, isDown: down, isRepeat: isRepeat, modifiers: modifiers)
    }

    @Test(arguments: [(0, MediaKey.volumeUp), (1, .volumeDown), (7, .mute), (2, .brightnessUp), (3, .brightnessDown)])
    func readsTheKeysOfTheIndicators(code: Int, key: MediaKey) {
        #expect(MediaKeyPress(subtype: 8, data: Self.data(code), flags: 0) == Self.press(key))
        #expect(MediaKeyPress(subtype: 8, data: Self.data(code, down: false), flags: 0) == Self.press(key, down: false))
        #expect(MediaKeyPress(subtype: 8, data: Self.data(code, isRepeat: true), flags: 0) == Self.press(key, isRepeat: true))
    }

    @Test func leavesEverythingElseAlone() {
        for code in [4, 5, 10, 14, 16, 17, 18, 19, 20, 21, 22, 23] {
            #expect(MediaKeyPress(subtype: 8, data: Self.data(code), flags: 0) == nil)
        }
        #expect(MediaKeyPress(subtype: 7, data: Self.data(0), flags: 0) == nil)
        #expect(MediaKeyPress(subtype: 8, data: 0, flags: 0) == nil)
        #expect(MediaKeyPress(subtype: 8, data: -1, flags: 0) == nil)
    }

    @Test func readsTheModifiersAndIgnoresTheRest() {
        let press = MediaKeyPress(subtype: 8, data: Self.data(0), flags: 0x20000 | 0x80000 | 0x800000 | 0x10000 | 0x100)
        #expect(press?.modifiers == [.shift, .option])
        #expect(MediaKeyPress(subtype: 8, data: Self.data(0), flags: 0x40000 | 0x100000)?.modifiers == [.control, .command])
    }

    @Test func otherShortcutsWithTheseKeysBelongToTheSystem() {
        #expect(Self.press(.volumeUp).isPlain)
        #expect(Self.press(.volumeUp, [.shift]).isPlain)
        #expect(Self.press(.volumeUp, [.shift, .option]).isPlain)
        for modifiers in [[.option], [.control], [.command], [.control, .shift], [.command, .option, .shift]] as [MediaKeyPress.Modifiers] {
            #expect(!Self.press(.brightnessUp, modifiers).isPlain)
        }
    }

    @Test func onlyOptionAndShiftTogetherMakeAFineStep() {
        #expect(Self.press(.volumeUp, [.shift, .option]).isFine)
        #expect(!Self.press(.volumeUp, [.shift]).isFine)
        #expect(!Self.press(.volumeUp).isFine)
    }
}

struct KeyFilterTests {
    var filter = KeyFilter()

    private mutating func takes(_ key: MediaKey, down: Bool = true, isRepeat: Bool = false, isReady: Bool = true, _ modifiers: MediaKeyPress.Modifiers = []) -> Bool {
        filter.takes(MediaKeyTests.press(key, down: down, isRepeat: isRepeat, modifiers), isReady: isReady)
    }

    @Test mutating func repeatsGoWhereTheirPressWent() {
        filter.claimed = [.volumeUp]
        #expect(!takes(.volumeUp, [.option]))
        #expect(!takes(.volumeUp, isRepeat: true))
        #expect(!takes(.volumeUp, down: false))

        filter.claimed = []
        #expect(!takes(.volumeUp))
        filter.claimed = [.volumeUp]
        #expect(!takes(.volumeUp, isRepeat: true))
        #expect(!takes(.volumeUp, down: false))
        #expect(takes(.volumeUp))
    }

    @Test mutating func whileNobodyIsReadyNewPressesGoToTheSystem() {
        filter.claimed = [.volumeUp, .volumeDown]
        #expect(takes(.volumeUp))
        #expect(takes(.volumeUp, isRepeat: true, isReady: false))
        #expect(takes(.volumeUp, down: false, isReady: false))
        #expect(!takes(.volumeDown, isReady: false))
        #expect(!takes(.volumeDown, down: false, isReady: false))
    }

    @Test mutating func takesOnlyWhatWasClaimed() {
        filter.claimed = [.volumeUp, .volumeDown]
        #expect(takes(.volumeUp))
        #expect(!takes(.mute))
        #expect(!takes(.brightnessUp))
        #expect(!takes(.volumeUp, [.option]))
    }

    @Test mutating func aReleaseGoesWhereItsPressWent() {
        filter.claimed = [.volumeUp, .volumeDown]
        #expect(takes(.volumeUp))
        filter.claimed = []
        #expect(takes(.volumeUp, down: false))

        #expect(!takes(.volumeDown))
        filter.claimed = [.volumeUp, .volumeDown]
        #expect(!takes(.volumeDown, down: false))
    }

    @Test mutating func aHeldKeyGoesBackToTheSystemAsSoonAsItIsNotClaimed() {
        filter.claimed = [.volumeUp, .volumeDown]
        #expect(takes(.volumeUp))
        filter.claimed = []
        #expect(!takes(.volumeUp, isRepeat: true))
        #expect(!takes(.volumeUp, down: false))
    }
}
