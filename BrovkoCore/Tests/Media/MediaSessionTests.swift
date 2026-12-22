import Foundation
import Testing
@testable import BrovkoCore

struct MediaSessionTests {
    var session = MediaSession()
    let red = NowPlaying.Artwork(Data([1]))
    let blue = NowPlaying.Artwork(Data([2]))

    private func song(_ title: String, isPlaying: Bool = true, artwork: NowPlaying.Artwork? = nil) -> NowPlaying {
        var song = NowPlaying(app: "player", title: title)
        song.isPlaying = isPlaying
        song.artwork = artwork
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
}
