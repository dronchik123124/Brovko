import Foundation
import Testing
@testable import LiveNotchCore

struct WaveAnalyzerTests {
    private func tone(_ frequency: Double, amplitude: Float = 0.5, seconds: Double = 0.5, rate: Double = 48000) -> [Float] {
        (0..<Int(seconds * rate)).map { amplitude * Float(sin(2 * .pi * frequency * Double($0) / rate)) }
    }

    private func play(_ sound: [Float], in analyzer: WaveAnalyzer?, chunk: Int = 512, stride: Int = 1) -> WaveSnapshot? {
        var last: WaveSnapshot?
        sound.withUnsafeBufferPointer { buffer in
            var start = 0
            while start < buffer.count {
                let count = min(chunk * stride, buffer.count - start)
                last = analyzer?.feed(buffer.baseAddress! + start, count: count / stride, stride: stride) ?? last
                start += count
            }
        }
        return last
    }

    @Test(arguments: [16000.0, 24000, 44100, 48000, 96000, 192000], [(80.0, 0), (250, 1), (700, 2), (2200, 3), (6000, 4)])
    func aToneMovesItsOwnBar(rate: Double, tone: (frequency: Double, bar: Int)) throws {
        let analyzer = try #require(WaveAnalyzer(sampleRate: rate))
        let levels = try #require(play(self.tone(tone.frequency, rate: rate), in: analyzer)).levels
        #expect(levels[tone.bar] > 0.95)
        // A short window lets some of the tone into the next bar, but never further
        for bar in 0..<WaveScore.barCount where abs(bar - tone.bar) > 1 { #expect(levels[bar] < 0.35) }
    }

    @Test func zerosAreRecognised() throws {
        let analyzer = try #require(WaveAnalyzer(sampleRate: 48000))
        let snapshot = try #require(play([Float](repeating: 0, count: 48000 * 4), in: analyzer))
        #expect(!snapshot.hasHeard)
        #expect(snapshot.silentSeconds > 3.9)
        #expect(snapshot.levels == SIMD8())
    }

    @Test func theFaintestSoundIsNotARefusal() throws {
        let analyzer = try #require(WaveAnalyzer(sampleRate: 48000))
        let snapshot = try #require(play(tone(300, amplitude: 1e-6), in: analyzer))
        #expect(snapshot.hasHeard)
        #expect(snapshot.silentSeconds < 0.1)
        #expect(snapshot.levels.max() < 0.05)
    }

    @Test func barsFallAfterTheSoundEnds() throws {
        let analyzer = try #require(WaveAnalyzer(sampleRate: 48000))
        _ = play(tone(700), in: analyzer)
        let soon = try #require(play([Float](repeating: 0, count: 4800), in: analyzer))
        let later = try #require(play([Float](repeating: 0, count: 48000), in: analyzer))
        #expect(soon.levels[2] > 0.3)
        #expect(later.levels[2] < 0.01)
    }

    @Test func aQuietSongFillsTheBarsToo() throws {
        let analyzer = try #require(WaveAnalyzer(sampleRate: 48000))
        let snapshot = try #require(play(tone(700, amplitude: 0.02, seconds: 1), in: analyzer))
        #expect(snapshot.levels[2] > 0.8)
    }

    @Test(arguments: [1, 7, 128, 441, 1024, 4096])
    func theSizeOfAPieceDoesNotMatter(chunk: Int) throws {
        let sound = tone(700) + tone(90)
        let expected = try #require(play(sound, in: WaveAnalyzer(sampleRate: 48000), chunk: 512))
        let actual = try #require(play(sound, in: WaveAnalyzer(sampleRate: 48000), chunk: chunk))
        #expect(expected.levels == actual.levels)
    }

    @Test func onlyTheFirstChannelOfAStereoStreamIsRead() throws {
        let left = tone(700), right = tone(80)
        let both = zip(left, right).flatMap { [$0, $1] }
        let mono = try #require(play(left, in: WaveAnalyzer(sampleRate: 48000)))
        let stereo = try #require(play(both, in: WaveAnalyzer(sampleRate: 48000), stride: 2))
        #expect(mono.levels == stereo.levels)
    }

    @Test func strangeRatesAreRefused() {
        #expect(WaveAnalyzer(sampleRate: 0) == nil)
        #expect(WaveAnalyzer(sampleRate: .nan) == nil)
    }
}
