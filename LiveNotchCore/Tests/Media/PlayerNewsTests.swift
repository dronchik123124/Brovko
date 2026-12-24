import Foundation
import Testing
@testable import LiveNotchCore

struct PlayerNewsTests {
    @Test func spotifyTellsAlmostEverything() throws {
        let news = try #require(PlayerNews(from: .spotify, [
            "Player State": "Playing", "Name": "Copper Birds", "Artist": "Mara Quill", "Album": "Low Orchard",
            "Duration": 241_000, "Playback Position": 12.5, "Track ID": "spotify:track:0123456789abcdefABCDEF",
        ], at: 100))
        let now = try #require(news.nowPlaying)
        #expect(now.isPlaying)
        #expect(now.duration == 241)
        #expect(now.seconds(at: 102) == 14.5)
        #expect(news.identifier.flatMap(MediaLink.spotify)?.absoluteString == "https://open.spotify.com/track/0123456789abcdefABCDEF")
    }

    @Test func musicDoesNotTellWhereItIs() throws {
        let news = try #require(PlayerNews(from: .music, [
            "Player State": "Paused", "Name": "Paper Lanterns", "Total Time": 214_360, "PersistentID": Int64(-5),
        ], at: 100))
        let now = try #require(news.nowPlaying)
        #expect(!now.isPlaying)
        #expect(now.duration == 214.36)
        #expect(now.position == nil)
        #expect(!now.hasSlider)
        #expect(now.artist.isEmpty)
    }

    @Test func aStateWithoutASongIsNotTheEnd() throws {
        let news = try #require(PlayerNews(from: .music, ["Player State": "Stopped"], at: 0))
        #expect(news.nowPlaying == nil)
        #expect(!news.isPlaying)
    }

    @Test func strangeMessagesAreIgnored() {
        #expect(PlayerNews(from: .music, [:], at: 0) == nil)
        #expect(PlayerNews(from: .music, ["Player State": 1], at: 0) == nil)
        #expect(PlayerNews(from: .spotify, ["Player State": "Playing", "Name": 5, "Duration": "x"], at: 0)?.nowPlaying == nil)
    }

    @Test(arguments: [
        "", "spotify:local:a:b:c", "spotify:ad:0123456789abcdefABCDEF", "spotify:track:short",
        "spotify:track:0123456789abcdefABCD/F", "http:track:0123456789abcdefABCDEF",
    ])
    func whatHasNoPageHasNoLink(identifier: String) {
        #expect(MediaLink.spotify(identifier) == nil)
    }
}
