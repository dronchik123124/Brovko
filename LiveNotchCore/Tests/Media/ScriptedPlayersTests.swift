import Foundation
import Testing
@testable import LiveNotchCore

struct ScriptedPlayersTests {
    var players = ScriptedPlayers()
    let red = NowPlaying.Artwork(Data([1]))

    private func news(_ player: ScriptedPlayer, _ state: String, _ title: String? = nil, position: Double? = nil) -> PlayerNews {
        var info: [String: Any] = ["Player State": state]
        info["Name"] = title
        info["Total Time"] = 200_000
        info["Duration"] = 200_000
        info["Playback Position"] = position
        return PlayerNews(from: player, info, at: 0)!
    }

    private func answer(_ title: String, isPlaying: Bool = true, at seconds: Double, time: Double) -> NowPlaying {
        var now = NowPlaying(app: "com.apple.Music", title: title)
        now.isPlaying = isPlaying
        now.position = PlayPosition(seconds: seconds, time: time)
        now.shuffle = .tracks
        return now
    }

    @Test mutating func newsKeepWhatWasLearntAboutTheSameTrack() {
        players.hear(news(.music, "Playing", "one"), at: 0)
        #expect(players.nowPlaying?.hasSlider == false)
        players.learn(answer("one", at: 30, time: 0), from: .music, at: 0)
        players.learn(red, of: players.track(of: .music)!, from: .music)
        players.hear(news(.music, "Paused", "one"), at: 10)
        #expect(players.nowPlaying?.isPlaying == false)
        #expect(players.nowPlaying?.seconds(at: 100) == 40)
        #expect(players.nowPlaying?.shuffle == .tracks)
        #expect(players.nowPlaying?.artwork == red)
    }

    @Test mutating func aNewTrackBeginsWithNothingOfTheOldOne() {
        players.learn(answer("one", at: 30, time: 0), from: .music, at: 0)
        players.learn(red, of: players.track(of: .music)!, from: .music)
        players.hear(news(.music, "Playing", "two"), at: 10)
        #expect(players.nowPlaying?.title == "two")
        #expect(players.nowPlaying?.artwork == nil)
        #expect(players.nowPlaying?.position == nil)
        // The cover of the first one was on its way for too long
        players.learn(red, of: NowPlaying.Track(app: "com.apple.Music", title: "one", artist: ""), from: .music)
        #expect(players.nowPlaying?.artwork == nil)
    }

    @Test mutating func aSecondPressAsksForTheOppositeBeforeThePlayerAnswers() {
        players.hear(news(.spotify, "Playing", "one", position: 0), at: 0)
        for mode in [NowPlaying.Shuffle.tracks, .off, .tracks] {
            let order = players.nowPlaying?.order(.changeShuffle)
            #expect(order == .shuffle(mode))
            players.took(order!, .spotify, at: 0)
        }
        for mode in [NowPlaying.Repeat.playlist, .track, .playlist] {
            let order = players.nowPlaying?.order(.changeRepeat)
            #expect(order == .repeats(mode))
            players.took(order!, .spotify, at: 0)
            #expect(players.nowPlaying?.repeats == (mode == .track ? .off : mode))
        }
    }

    @Test mutating func aLateAnswerDoesNotTakeAnOrderBack() {
        var old = NowPlaying(app: "com.spotify.client", title: "one")
        (old.isPlaying, old.shuffle, old.repeats) = (true, .off, .off)
        players.learn(old, from: .spotify, at: 0)
        players.took(.shuffle(.tracks), .spotify, at: 10)
        players.took(.repeats(.playlist), .spotify, at: 11)
        // Something happens in the player, so it is asked again and still tells the old state
        players.hear(news(.spotify, "Paused", "one", position: 5), at: 11.1)
        players.learn(old, from: .spotify, at: 11.3)
        #expect(players.nowPlaying?.shuffle == .tracks)
        #expect(players.nowPlaying?.repeats == .playlist)
        // Even about another song
        players.hear(news(.spotify, "Playing", "two", position: 0), at: 12)
        old.title = "two"
        players.learn(old, from: .spotify, at: 12.2)
        #expect(players.nowPlaying?.shuffle == .tracks)
        // After its time the player knows better, for example that it did not listen
        players.learn(old, from: .spotify, at: 10 + ScriptedPlayers.slowReaction)
        #expect(players.nowPlaying?.shuffle == .off)
        #expect(players.nowPlaying?.repeats == .playlist)
        players.learn(old, from: .spotify, at: 11 + ScriptedPlayers.slowReaction)
        #expect(players.nowPlaying?.repeats == .off)
    }

    @Test mutating func aPlayerThatCannotShuffleNowIsBelieved() {
        var now = NowPlaying(app: "com.spotify.client", title: "one")
        (now.isPlaying, now.shuffle) = (true, .off)
        players.learn(now, from: .spotify, at: 0)
        players.took(.shuffle(.tracks), .spotify, at: 10)
        now.shuffle = nil
        players.learn(now, from: .spotify, at: 11)
        #expect(players.nowPlaying?.shuffle == nil)
    }

    @Test mutating func betweenTwoSongsThereIsNothing() {
        players.hear(news(.spotify, "Paused", "waiting"), at: 0)
        players.hear(news(.music, "Playing", "one"), at: 1)
        players.hear(news(.music, "Stopped"), at: 2)
        // Not the paused track of the other player
        #expect(players.nowPlaying == nil)
        players.hear(news(.music, "Playing", "two"), at: 2.1)
        #expect(players.nowPlaying?.title == "two")
    }

    @Test mutating func theOneThatBeganLastIsShown() {
        players.hear(news(.music, "Playing", "one"), at: 0)
        players.hear(news(.spotify, "Playing", "other", position: 3), at: 1)
        #expect(players.nowPlaying?.title == "other")
        // The first one goes on and changes its track, but it did not begin just now
        players.hear(news(.music, "Playing", "two"), at: 2)
        #expect(players.nowPlaying?.title == "other")
        players.hear(news(.spotify, "Paused", "other", position: 4), at: 3)
        #expect(players.nowPlaying?.title == "two")
        players.forget(.music)
        #expect(players.nowPlaying == nil)
    }

    @Test mutating func aPlayerThatMayNotBeControlledHasNoButtons() {
        players.hear(news(.music, "Playing", "one"), at: 0)
        #expect(players.nowPlaying?.can(.next) == true)
        players.refused = [.music]
        #expect(players.nowPlaying?.playPauseCommand == nil)
        #expect(players.nowPlaying?.skips.isEmpty == true)
    }
}

struct AdapterDoubtTests {
    var doubt = AdapterDoubt()

    @Test mutating func aPlayerThatTheAdapterDoesNotHearIsSuspicious() {
        doubt.playerSaid(isPlaying: true, at: 10)
        doubt.playerSaid(isPlaying: true, at: 12)
        #expect(doubt.nextCheck == 10 + AdapterDoubt.patience)
        #expect(!doubt.isDeaf(at: 14))
        #expect(doubt.isDeaf(at: 15))
    }

    @Test mutating func anAdapterThatHearsIsFine() {
        doubt.playerSaid(isPlaying: true, at: 10)
        doubt.adapterSaid(NowPlaying(app: "player", title: "one"))
        #expect(doubt.nextCheck == nil)
        doubt.playerSaid(isPlaying: true, at: 20)
        #expect(!doubt.isDeaf(at: 100))
    }

    @Test mutating func aPauseEndsTheDoubt() {
        doubt.playerSaid(isPlaying: true, at: 10)
        doubt.playerSaid(isPlaying: false, at: 11)
        #expect(!doubt.isDeaf(at: 100))
    }
}
