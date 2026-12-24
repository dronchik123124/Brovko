import Testing
@testable import LiveNotchCore

struct LiveWaveRulesTests {
    @Test func everyConditionCounts() {
        var all = LiveWaveConditions()
        all.isEnabled = true
        all.isPlaying = true
        all.isVisible = true
        #expect(all.wantsSound)
        for path in [\LiveWaveConditions.isEnabled, \.isPlaying, \.isVisible, \.isAwake] {
            var some = all
            some[keyPath: path] = false
            #expect(!some.wantsSound)
        }
        all.reduceMotion = true
        #expect(!all.wantsSound)
    }

    private func verdict(
        heard: Double = 10, silent: Double = 0, hasHeard: Bool = true, wasHeard: Bool = false, since: Double = 10, running: Bool = true
    ) -> LiveWaveVerdict {
        LiveWaveVerdict(
            WaveSnapshot(heardSeconds: heard, silentSeconds: silent, hasHeard: hasHeard),
            sinceStart: since, wasHeard: wasHeard, isOutputRunning: running
        )
    }

    @Test func soundIsSound() { #expect(verdict() == .sound) }

    @Test func aRefusalLooksLikeSilenceOfAPlayerThatPlays() {
        #expect(verdict(heard: 2.9, silent: 2.9, hasHeard: false) == .waiting)
        #expect(verdict(heard: 3.1, silent: 3.1, hasHeard: false) == .nothing)
        #expect(verdict(heard: 9, silent: 9, hasHeard: false, running: false) == .waiting)
    }

    @Test func noSamplesAtAllIsTheSame() {
        #expect(verdict(heard: 0, hasHeard: false, since: 1) == .waiting)
        #expect(verdict(heard: 0, hasHeard: false, since: 4) == .nothing)
    }

    /// The person turned the player down, or the song has a pause in it.
    @Test func aLongSilenceAfterSoundIsNotARefusal() {
        #expect(verdict(silent: 2) == .sound)
        #expect(verdict(silent: 4) == .waiting)
        #expect(verdict(silent: 4, running: false) == .waiting)
        // Every start counts anew, for a new pair of headphones too, but the permission is still there
        #expect(verdict(heard: 4, silent: 4, hasHeard: false, wasHeard: true) == .waiting)
        #expect(verdict(heard: 0, hasHeard: false, wasHeard: true, since: 4) == .waiting)
    }

    // The shape of these lists was seen on a real Mac, the numbers are made up
    private let safari = AudioProcess(object: 1, pid: 100, bundleID: "com.apple.Safari")
    private let safariSound = AudioProcess(object: 2, pid: 101, bundleID: "com.apple.WebKit.GPU", responsiblePID: 100, isPlaying: true)
    private let otherWebKit = AudioProcess(object: 3, pid: 102, bundleID: "com.apple.WebKit.GPU", responsiblePID: 300, isPlaying: true)
    private let chrome = AudioProcess(object: 4, pid: 200, bundleID: "com.google.Chrome")
    private let chromeSound = AudioProcess(object: 5, pid: 201, bundleID: "com.google.Chrome.helper", responsiblePID: 200, isPlaying: true)
    private let chromeCanary = AudioProcess(object: 6, pid: 400, bundleID: "com.google.ChromeCanary", isPlaying: true)
    private let nameless = AudioProcess(object: 7, pid: 500, bundleID: nil, isPlaying: true)
    private var all: [AudioProcess] { [safari, safariSound, otherWebKit, chrome, chromeSound, chromeCanary, nameless] }

    @Test func safariPlaysThroughItsOwnHelperOnly() {
        #expect(SoundSource(bundleID: "com.apple.Safari", appPIDs: [100]).processes(among: all) == [safariSound])
        // The media source names the helper, which is enough without the private function
        #expect(SoundSource(bundleID: "com.apple.Safari", pid: 101).processes(among: all) == [safariSound])
    }

    @Test func chromeIsNotMistakenForItsNeighbour() {
        #expect(SoundSource(bundleID: "com.google.Chrome").processes(among: all) == [chromeSound])
    }

    @Test func aPlayerThatIsSilentRightNowIsStillFound() {
        let spotify = AudioProcess(object: 8, pid: 600, bundleID: "com.spotify.client")
        #expect(SoundSource(bundleID: "com.spotify.client").processes(among: all + [spotify]) == [spotify])
        #expect(SoundSource(bundleID: "com.apple.Music").processes(among: all).isEmpty)
    }
}
