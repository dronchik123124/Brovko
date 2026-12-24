import Foundation
import Testing
@testable import LiveNotchCore

struct MediaSessionTests {
    var session = MediaSession()
    let red = NowPlaying.Artwork(Data([1]))
    let blue = NowPlaying.Artwork(Data([2]))

    private func song(_ title: String, isPlaying: Bool = true, artwork: NowPlaying.Artwork? = nil, album: String = "") -> NowPlaying {
        var song = NowPlaying(app: "player", title: title)
        song.isPlaying = isPlaying
        song.artwork = artwork
        song.album = album
        return song
    }

    @Test mutating func aSongStartsTheActivity() {
        #expect(session.receive(song("one"), at: 0) == [.started, .newTrack])
        #expect(session.isActive)
        #expect(session.nextCheck == nil)
        #expect(session.receive(song("one", artwork: red), at: 1).isEmpty)
        #expect(session.shown?.artwork == red)
    }

    @Test mutating func aSongThatWaitsPausedDoesNotComeUpByItself() {
        #expect(session.receive(song("one", isPlaying: false), at: 0).isEmpty)
        #expect(!session.isActive)
        #expect(session.nextCheck == nil)
        #expect(session.receive(song("one"), at: 100) == [.started, .newTrack])
    }

    @Test mutating func theGapBetweenTwoSongsIsNotTheEnd() {
        _ = session.receive(song("one", artwork: red), at: 0)
        #expect(session.receive(nil, at: 10).isEmpty)
        #expect(session.shown?.title == "one")
        #expect(session.check(at: 10.5).isEmpty)
        #expect(session.receive(song("two"), at: 10.6) == [.newTrack])
        #expect(session.shown?.artwork == red)
        #expect(session.receive(song("two", artwork: blue), at: 11).isEmpty)
        #expect(session.shown?.artwork == blue)
        #expect(session.nextCheck == nil)
    }

    @Test mutating func aCoverThatNeverComesDoesNotLeaveTheOldOneForGood() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("two"), at: 10)
        // More news without a cover does not start the wait again
        _ = session.receive(song("two"), at: 11)
        #expect(session.nextCheck == 10 + MediaSession.coverPatience)
        #expect(session.check(at: 12).isEmpty)
        #expect(session.shown?.artwork == nil)
        #expect(session.isActive)
    }

    @Test mutating func aGapDoesNotTurnABorrowedCoverIntoItsOwn() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("two"), at: 10)
        _ = session.receive(nil, at: 10.5)
        _ = session.receive(song("two"), at: 11)
        _ = session.check(at: 11 + MediaSession.coverPatience)
        #expect(session.shown?.artwork == nil)
        #expect(session.isActive)
    }

    @Test mutating func aSongKeepsItsOwnCover() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("one", isPlaying: false), at: 1)
        #expect(session.shown?.artwork == red)
        _ = session.check(at: 5)
        #expect(session.shown?.artwork == red)
    }

    @Test mutating func whenNothingFollowsTheActivityEnds() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(nil, at: 10)
        _ = session.receive(nil, at: 11)
        #expect(session.nextCheck == 10 + MediaSession.gap)
        #expect(session.check(at: 11.3) == [.ended])
        #expect(session.shown == nil)
        #expect(session.nextCheck == nil)
        #expect(session.receive(nil, at: 20).isEmpty)
    }

    @Test mutating func aPauseHidesItAfterAWhileAndPlayingBringsItBack() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("one", isPlaying: false), at: 10)
        _ = session.receive(song("one", isPlaying: false), at: 15)
        #expect(session.nextCheck == 20)
        #expect(session.check(at: 19).isEmpty)
        #expect(session.check(at: 20) == [.ended])
        #expect(session.shown?.title == "one")
        #expect(session.receive(song("one"), at: 60) == [.started])
        #expect(session.shown?.artwork == red)
    }

    @Test mutating func aShortPauseChangesNothing() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(song("one", isPlaying: false), at: 10)
        #expect(session.receive(song("one"), at: 12).isEmpty)
        #expect(session.nextCheck == nil)
        #expect(session.check(at: 30).isEmpty)
    }

    @Test mutating func aPausedPlayerThatQuitsLeavesSoon() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(song("one", isPlaying: false), at: 10)
        _ = session.receive(nil, at: 11)
        #expect(session.nextCheck == 11 + MediaSession.gap)
        #expect(session.check(at: 13) == [.ended])
        #expect(session.shown == nil)
    }

    @Test mutating func aPauseWaitsWhileSomebodyLooksAtTheCard() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(song("one", isPlaying: false), at: 10)
        #expect(session.check(at: 20, isWatched: true).isEmpty)
        #expect(session.isActive)
        #expect(session.nextCheck == 30)
        #expect(session.check(at: 30) == [.ended])
    }

    @Test mutating func aPlayerThatQuitLeavesEvenAnOpenCard() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(nil, at: 10)
        #expect(session.check(at: 12, isWatched: true) == [.ended])
    }

    @Test mutating func theCoverTurnsOverOnceForEveryTrack() {
        _ = session.receive(song("one"), at: 0)
        _ = session.receive(song("one", artwork: red), at: 1)
        #expect(session.coverTurns == 0)
        // A sharper copy of the same cover
        _ = session.receive(song("one", artwork: blue), at: 2)
        #expect(session.coverTurns == 0)
        _ = session.receive(song("two"), at: 10)
        #expect(session.coverTurns == 0)
        _ = session.receive(song("two", artwork: red, album: "album"), at: 10.3)
        #expect(session.coverTurns == 1)
        // The next song of an album has the same picture and turns all the same
        _ = session.receive(song("three", album: "album"), at: 20)
        _ = session.receive(song("three", artwork: red, album: "album"), at: 20.1)
        #expect(session.coverTurns == 2)
        #expect(session.nextCheck == nil)
    }

    @Test mutating func aVideoWithThePictureOfTheLastOneTurnsWhenItsOwnComes() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("two"), at: 10)
        _ = session.receive(song("two", artwork: red), at: 10.2)
        #expect(session.coverTurns == 0)
        _ = session.receive(song("two", artwork: blue), at: 11)
        #expect(session.shown?.artwork == blue)
        #expect(session.coverTurns == 1)
        #expect(session.nextCheck == nil)
    }

    @Test mutating func aNewNameForTheSameVideoTurnsNothing() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("one in Ukrainian", artwork: red), at: 1)
        // More of the same does not start the wait again
        _ = session.receive(song("one in Ukrainian", artwork: red), at: 2)
        #expect(session.nextCheck == 1 + MediaSession.coverPatience)
        #expect(session.check(at: 3).isEmpty)
        #expect(session.shown?.artwork == red)
        #expect(session.nextCheck == nil)
        // A sharper copy, long after that
        _ = session.receive(song("one in Ukrainian", artwork: blue), at: 5)
        #expect(session.coverTurns == 0)
    }

    @Test mutating func theCoverTurnsAwayWhenTheNextTrackHasNone() {
        _ = session.receive(song("one", artwork: red), at: 0)
        _ = session.receive(song("two"), at: 10)
        _ = session.check(at: 12)
        #expect(session.coverTurns == 1)
        _ = session.receive(song("three"), at: 20)
        #expect(session.coverTurns == 1)
        _ = session.receive(song("three", artwork: blue), at: 20.5)
        #expect(session.coverTurns == 2)
    }

    @Test mutating func aSongChosenDuringAPauseIsAnnouncedWhenItPlays() {
        _ = session.receive(song("one"), at: 0)
        #expect(session.receive(song("two", isPlaying: false), at: 1).isEmpty)
        #expect(session.receive(song("two"), at: 2) == [.newTrack])
    }

    @Test mutating func nobodyAnnouncesAnAdvertisement() {
        _ = session.receive(song("one"), at: 0)
        var advertisement = song("Advertisement")
        advertisement.isAdvertisement = true
        #expect(session.receive(advertisement, at: 1).isEmpty)
        #expect(session.receive(song("one"), at: 30).isEmpty)
        #expect(session.receive(song("two"), at: 60) == [.newTrack])
    }

    @Test mutating func behindThePlayerNothingIsTold() {
        _ = session.receive(song("one"), at: 0)
        #expect(session.cover(true) == [.ended])
        #expect(session.cover(true).isEmpty)
        #expect(session.receive(song("two"), at: 5).isEmpty)
        // The name of a song that began behind the player is old news
        #expect(session.cover(false) == [.started])
        #expect(session.receive(song("two"), at: 6).isEmpty)
        #expect(session.receive(song("three"), at: 7) == [.newTrack])
    }

    @Test mutating func aSongThatEndedBehindThePlayerDoesNotComeBack() {
        _ = session.receive(song("one"), at: 0)
        _ = session.cover(true)
        _ = session.receive(song("one", isPlaying: false), at: 1)
        #expect(session.check(at: 1 + session.idleDuration).isEmpty)
        #expect(session.cover(false).isEmpty)
        #expect(session.receive(song("one"), at: 100) == [.started])
    }
}
