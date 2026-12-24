import Testing
@testable import LiveNotchCore

struct MediaOrderTests {
    var song = NowPlaying(app: "player", title: "one")

    @Test func ordersBecomeTheWordsOfTheAdapter() {
        #expect(MediaOrder.command(.togglePlayPause).arguments == ["send", "2"])
        #expect(MediaOrder.seek(61.5).arguments == ["seek", "61500000"])
        #expect(MediaOrder.seek(-3).arguments == ["seek", "0"])
        #expect(MediaOrder.shuffle(.tracks).arguments == ["shuffle", "3"])
        #expect(MediaOrder.repeats(.off).arguments == ["repeat", "1"])
    }

    @Test mutating func nothingIsAskedOfAPlayerThatCannotDoIt() {
        song.commands = [.pause, .seek]
        #expect(song.order(.next) == nil)
        #expect(song.order(.changeShuffle) == nil)
        #expect(song.order(.pause) == .command(.pause))
        #expect(song.extraButton(.shuffle) == nil)
        #expect(song.skips.isEmpty)
    }

    @Test mutating func shuffleAndRepeatGoRound() {
        song.commands = [.changeShuffle, .changeRepeat]
        #expect(song.order(.changeShuffle) == .shuffle(.tracks))
        song.shuffle = .albums
        #expect(song.order(.changeShuffle) == .shuffle(.off))
        #expect(song.order(.changeRepeat) == .repeats(.playlist))
        song.repeats = .playlist
        #expect(song.order(.changeRepeat) == .repeats(.track))
        song.repeats = .track
        #expect(song.order(.changeRepeat) == .repeats(.off))
    }

    @Test mutating func theExtraButtonIsWhatThePlayerHas() {
        #expect(song.extraButton(.shuffle) == nil)
        song.commands = [.changeRepeat]
        #expect(song.extraButton(.shuffle) == .repeats)
        song.commands = [.changeRepeat, .changeShuffle, .next]
        #expect(song.extraButton(.shuffle) == .shuffle)
        #expect(song.extraButton(.repeats) == .repeats)
        #expect(song.skips == [.next])
    }

    @Test(arguments: [
        ("com.apple.Music", ExtraButton.favorite, ExtraButton.favorite), ("com.apple.Music", .copyLink, .shuffle),
        ("com.spotify.client", .favorite, .shuffle), ("com.spotify.client", .copyLink, .copyLink),
        ("com.apple.Safari", .copyLink, .copyLink), ("com.google.Chrome", .copyLink, .copyLink),
        ("org.mozilla.firefox", .copyLink, .shuffle),
    ])
    func someButtonsBelongToOnePlayer(app: String, wanted: ExtraButton, button: ExtraButton) {
        var song = NowPlaying(app: app, title: "one")
        song.commands = [.changeShuffle]
        #expect(song.extraButton(wanted) == button)
    }
}
