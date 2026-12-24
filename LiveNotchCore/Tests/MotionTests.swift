import Foundation
import Testing
@testable import LiveNotchCore

struct MotionTests {
    @Test func standardPresetUsesTheAgreedNumbers() {
        let motion = Motion()
        #expect(motion.spring(for: .hoverIn) == SpringCurve(duration: 0.35, bounce: 0.35))
        #expect(motion.spring(for: .open) == SpringCurve(duration: 0.45, bounce: 0.22))
        #expect(abs(motion.spring(for: .close).bounce - 0.12) < 0.002)
        #expect(motion.spring(for: .hudIn) == SpringCurve(duration: 0.35, bounce: 0.25))
        #expect(motion.spring(for: .push) == SpringCurve(duration: 0.40, bounce: 0.45))
    }

    @Test func speedShortensTheMove() {
        var settings = MotionSettings(preset: .custom)
        settings.custom.open.speed = 2
        #expect(Motion(settings).spring(for: .open).duration == 0.225)
        #expect(Motion(settings).spring(for: .hoverIn).duration == 0.35)
    }

    @Test func customValuesWaitUntilCustomIsChosen() {
        var settings = MotionSettings()
        settings.custom.hover.bounce = 0.6
        #expect(Motion(settings) == Motion())
        settings.preset = .custom
        #expect(Motion(settings).spring(for: .hoverIn).bounce == 0.6)
    }

    @Test(arguments: MotionPreset.allCases)
    func presetsStayInsideTheSliders(preset: MotionPreset) {
        let tunings = preset.tunings
        for tuning in [tunings.hover, tunings.open, tunings.hud, tunings.edge] {
            #expect(MotionTuning.speedRange.contains(tuning.speed))
            #expect(MotionTuning.bounceRange.contains(tuning.bounce))
        }
    }

    @Test(arguments: Motion.Move.allCases)
    func reduceMotionRemovesEveryBounce(move: Motion.Move) {
        let motion = Motion(MotionSettings(preset: .bouncy), reduceMotion: true)
        #expect(motion.spring(for: move).bounce == 0)
        #expect(motion.spring(for: move).duration <= 0.25)
        #expect(motion.hiddenContentBlur == 0)
        #expect(motion.hiddenContentScale == 1)
        #expect(motion.pushVelocity == 0)
    }

    @Test func settingsSurviveSaving() throws {
        var settings = MotionSettings(preset: .custom)
        settings.custom.edge = MotionTuning(speed: 1.3, bounce: 0.2)
        let data = try JSONEncoder().encode(settings)
        #expect(try JSONDecoder().decode(MotionSettings.self, from: data) == settings)
    }

    @Test func moveDependsOnWhatChanged() {
        let rules = IslandRules()
        func after(_ events: IslandEvent...) -> IslandState {
            var state = IslandState()
            for event in events { _ = state.handle(event, rules: rules) }
            return state
        }
        let volume = IslandEvent.overlay(.hud(HUD(kind: .volume, level: 0.4)), seconds: 1)
        let playing = IslandEvent.activityStarted(.nowPlaying)
        #expect(Motion.Move(from: after(), to: after(.pointerEntered)) == .hoverIn)
        #expect(Motion.Move(from: after(.pointerEntered), to: after()) == .hoverOut)
        #expect(Motion.Move(from: after(.pointerEntered), to: after(.clicked)) == .open)
        #expect(Motion.Move(from: after(.clicked), to: after(playing)) == .close)
        #expect(Motion.Move(from: after(playing), to: after(playing, volume)) == .hudIn)
        #expect(Motion.Move(from: after(playing, volume), to: after(playing)) == .hudOut)
        #expect(Motion.Move(from: after(.clicked), to: after(.clicked, volume)) == .hudIn)
        #expect(Motion.Move(from: after(.clicked, volume), to: after(.clicked)) == .hudOut)
        #expect(Motion.Move(from: after(), to: after(playing)) == .hudIn)
        #expect(Motion.Move(from: after(playing), to: after()) == .leave)
        #expect(Motion.Move(from: after(playing), to: after(playing, .swiped(.up))) == .hudOut)
        #expect(Motion.Move(from: after(playing), to: after(playing, .pointerEntered)) == .hoverIn)
        #expect(Motion.Move(from: after(playing, .pointerEntered), to: after(playing)) == .hoverOut)
    }
}
