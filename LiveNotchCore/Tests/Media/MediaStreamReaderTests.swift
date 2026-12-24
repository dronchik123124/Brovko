import Foundation
import Testing
@testable import LiveNotchCore

/// The file holds invented music in the shape that the adapter and macOS 27 really use.
private let recorded: [Data] = {
    let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "stream.jsonl")
    return (try? Data(contentsOf: file))?.split(separator: 0x0A).map { Data($0) } ?? []
}()

struct MediaStreamReaderTests {
    var reader = MediaStreamReader()

    /// Reads the recording up to a line, which are counted from one like in an editor.
    @discardableResult
    private mutating func play(through last: Int, from first: Int = 1, at time: Double = 0) -> NowPlaying? {
        for line in recorded[(first - 1)..<last] {
            let isUnderstood = reader.read(line, at: time)
            #expect(isUnderstood)
        }
        return reader.nowPlaying
    }

    private mutating func read(_ text: String, at time: Double = 0) -> NowPlaying? {
        reader.read(Data(text.utf8), at: time)
        return reader.nowPlaying
    }

    @Test mutating func nothingPlaysAtFirst() {
        #expect(recorded.count == 17)
        #expect(play(through: 1) == nil)
    }

    @Test mutating func aTrackComesWithoutItsCover() throws {
        let now = try #require(play(through: 2))
        #expect(now.app == "com.apple.Music")
        #expect(now.title == "Paper Lanterns")
        #expect(now.artist == "Harbour Lights Club")
        #expect(now.duration == 214.36)
        #expect(now.isPlaying)
        #expect(now.shuffle == .off)
        #expect(now.repeats == .off)
        #expect(now.commands == Set(MediaCommand.allCases))
        #expect(now.artwork == nil)
        #expect(now.hasSlider)
    }

    @Test mutating func theCoverIsAddedLater() throws {
        let before = try #require(play(through: 2))
        var after = try #require(play(through: 3, from: 3))
        #expect(after.artwork?.data.prefix(2) == Data([0xFF, 0xD8]))
        after.artwork = nil
        #expect(after == before)
    }

    @Test mutating func aPauseHoldsThePlaceUntilItIsKnownExactly() throws {
        play(through: 3)
        let half = try #require(play(through: 4, from: 4, at: 1_766_400_042.1))
        #expect(!half.isPlaying)
        #expect(abs(try #require(half.seconds(at: 1_766_400_050)) - 41.885) < 0.01)
        let whole = try #require(play(through: 5, from: 5, at: 1_766_400_042.2))
        #expect(whole.seconds(at: 1_766_400_050) == 41.872113)
    }

    @Test mutating func afterThePauseItGoesOnFromTheSamePlace() throws {
        play(through: 5, at: 1_766_400_042.2)
        let half = try #require(play(through: 6, from: 6, at: 1_766_400_060.5))
        #expect(half.seconds(at: 1_766_400_060.5) == 41.872113)
        let whole = try #require(play(through: 7, from: 7, at: 1_766_400_060.6))
        #expect(abs(try #require(whole.seconds(at: 1_766_400_070.5)) - 51.872113) < 1e-6)
    }

    @Test mutating func aJumpAndAValueThatWentAway() throws {
        let now = try #require(play(through: 9))
        #expect(now.seconds(at: 1_766_400_071.25) == 150)
        #expect(now.shuffle == .tracks)
        #expect(now.artwork != nil)
    }

    @Test mutating func anotherTrackReplacesEverything() throws {
        #expect(play(through: 10) == nil)
        let now = try #require(play(through: 11, from: 11))
        #expect(now.title == "Night Ferry (feat. Odd Compass) [2024 Remaster]")
        #expect(now.artwork == nil)
        #expect(now.seconds(at: 1_766_400_080.914003) == 0)
    }

    @Test mutating func aVideoBelongsToTheBrowserAndNotToItsHelper() throws {
        let now = try #require(play(through: 12))
        #expect(now.app == "com.apple.Safari")
        #expect(now.title.contains("\u{2028}"))
        #expect(now.album.isEmpty)
        #expect(now.commands == [.play, .pause, .seek])
        #expect(now.playPauseCommand == .pause)
        #expect(abs(try #require(now.seconds(at: 1_766_400_310.75)) - 327.004981) < 1e-6)
    }

    @Test mutating func aLiveStreamHasNoSlider() throws {
        let now = try #require(play(through: 13))
        #expect(now.duration == nil)
        #expect(!now.hasSlider)
        #expect(!now.can(.next))
        #expect(now.playPauseCommand == .togglePlayPause)
    }

    @Test mutating func anAdvertisementCannotBeSkipped() throws {
        let now = try #require(play(through: 14))
        #expect(now.isAdvertisement)
        #expect(now.commands == [.play, .pause, .togglePlayPause])
        #expect(now.position?.rate == 1)
    }

    @Test mutating func strangeValuesCostOnlyThemselves() throws {
        let now = try #require(play(through: 16))
        #expect(now.title == "Copper Birds")
        #expect(now.artist.isEmpty)
        #expect(now.duration == nil)
        #expect(now.commands == [.next])
        #expect(now.shuffle == nil)
        #expect(now.repeats == nil)
        #expect(now.artwork == nil)
        #expect(now.seconds(at: 1_766_401_300) == 0)
        #expect(play(through: 17, from: 17) == nil)
    }

    @Test mutating func whatIsNotALineOfTheAdapterChangesNothing() {
        play(through: 2)
        let before = reader.nowPlaying
        for text in ["", "{", "[]", "null", #"{"type":"other","payload":{}}"#, #"{"type":"data","diff":true}"#] {
            let isUnderstood = reader.read(Data(text.utf8), at: 0)
            #expect(!isUnderstood)
        }
        #expect(reader.nowPlaying == before)
    }

    @Test mutating func hugeNumbersDoNoHarm() throws {
        let now = try #require(read(
            #"{"type":"data","diff":false,"payload":{"title":"a","shuffleMode":1e300,"repeatMode":-1e300,"durationMicros":1e20,"elapsedTimeMicros":1e300}}"#
        ))
        #expect(now.shuffle == nil)
        #expect(now.duration == 1e14)
        #expect(now.seconds(at: 5) == 1e14)
    }

    @Test mutating func withoutATimeTheMomentOfArrivalCounts() throws {
        let now = try #require(read(#"{"type":"data","diff":false,"payload":{"title":"a","playing":true,"elapsedTimeMicros":2000000}}"#, at: 100))
        #expect(now.seconds(at: 103) == 5)
    }

    @Test func anAppThatSaysNothingAboutItsCommandsGetsTheUsualOnes() {
        var now = NowPlaying(app: "a", title: "b")
        #expect(now.can(.next))
        #expect(!now.can(.seek))
        #expect(now.playPauseCommand == .togglePlayPause)
        now.commands = []
        #expect(now.playPauseCommand == nil)
    }
}
