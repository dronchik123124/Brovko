import Testing
@testable import LiveNotchCore

struct ScrubberTests {
    var scrubber = Scrubber()
    var song = NowPlaying(app: "player", title: "one")

    init() {
        song.isPlaying = true
        song.duration = 200
        song.position = PlayPosition(seconds: 10, time: 1000)
    }

    @Test mutating func theSliderFollowsTheFingerAndNotTheSong() {
        #expect(scrubber.seconds(in: song, at: 1005) == 15)
        scrubber.drag(to: 120, on: song)
        #expect(scrubber.isHeld)
        #expect(scrubber.seconds(in: song, at: 1006) == 120)
        scrubber.follow(song, at: 1006)
        #expect(scrubber.seconds(in: song, at: 1006) == 120)
    }

    @Test mutating func afterTheDropItRunsOnFromTheNewPlaceUntilThePlayerAgrees() {
        scrubber.drag(to: 120, on: song)
        #expect(scrubber.drop(on: song, at: 1006) == 120)
        #expect(!scrubber.isHeld)
        #expect(scrubber.seconds(in: song, at: 1007) == 121)
        // Unrelated news with the old place
        scrubber.follow(song, at: 1007)
        #expect(scrubber.seconds(in: song, at: 1007) == 121)
        song.position = PlayPosition(seconds: 119.6, time: 1006.3)
        scrubber.follow(song, at: 1007)
        #expect(abs(scrubber.seconds(in: song, at: 1007)! - 120.3) < 0.001)
    }

    @Test mutating func aRefusedJumpGoesBack() {
        scrubber.drag(to: 120, on: song)
        _ = scrubber.drop(on: song, at: 1006)
        #expect(scrubber.seconds(in: song, at: 1007.9)! > 120)
        #expect(scrubber.seconds(in: song, at: 1008) == 18)
    }

    @Test mutating func aRefusedJumpIsForgottenEvenWithoutNews() {
        scrubber.drag(to: 120, on: song)
        _ = scrubber.drop(on: song, at: 1006)
        let asked = scrubber
        scrubber.expire(at: 1007)
        #expect(scrubber == asked)
        scrubber.expire(at: 1008)
        #expect(scrubber == Scrubber())
    }

    @Test mutating func aPausedSongStaysWhereItWasDropped() {
        song.isPlaying = false
        scrubber.drag(to: 50, on: song)
        _ = scrubber.drop(on: song, at: 1006)
        #expect(scrubber.seconds(in: song, at: 1007.5) == 50)
    }

    @Test mutating func anotherTrackForgetsTheJump() {
        scrubber.drag(to: 120, on: song)
        _ = scrubber.drop(on: song, at: 1006)
        var next = song
        next.title = "two"
        next.position = PlayPosition(seconds: 0, time: 1006.5)
        scrubber.follow(next, at: 1006.5)
        #expect(scrubber.seconds(in: next, at: 1007) == 0.5)
    }

    @Test mutating func aSongThatChangesUnderTheFingerIsNotMoved() {
        scrubber.drag(to: 120, on: song)
        var next = song
        next.title = "two"
        scrubber.follow(next, at: 1001)
        #expect(!scrubber.isHeld)
        // The finger is still down and moves on, but it was meant for the song before
        scrubber.drag(to: 121, on: next)
        #expect(!scrubber.isHeld)
        #expect(scrubber.drop(on: next, at: 1002) == nil)
        scrubber.drag(to: 30, on: next)
        #expect(scrubber.drop(on: next, at: 1003) == 30)
    }

    @Test mutating func nothingToDropMeansNothingToAsk() {
        #expect(scrubber.drop(on: song, at: 1000) == nil)
        scrubber.drag(to: 3, on: song)
        scrubber.cancel()
        #expect(scrubber.drop(on: song, at: 1000) == nil)
    }

    @Test(arguments: [(0.0, "0:00"), (-4, "0:00"), (7.9, "0:07"), (187, "3:07"), (3599, "59:59"), (3765, "1:02:45"), (.infinity, ""), (.nan, "")])
    func timeReadsLikeInAPlayer(seconds: Double, text: String) {
        #expect(TrackTime.text(seconds) == text)
    }

    @Test func onlyALongTitleMoves() {
        #expect(!Marquee(textWidth: 100, room: 100).isTooLong)
        #expect(!Marquee(textWidth: 100, room: 0).isTooLong)
        let long = Marquee(textWidth: 200, room: 100)
        #expect(long.moves)
        #expect(long.distance == 236)
        #expect((0.1..<0.5).contains(long.restShare))
        #expect(long.restShare + 2 * long.softeningShare < 1)
        #expect(!Marquee(textWidth: 200, room: 100, reduceMotion: true).moves)
    }
}
