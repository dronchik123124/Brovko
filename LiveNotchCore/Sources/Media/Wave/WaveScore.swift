import Foundation

/// The imitated wave: a short made-up tune, written down as the heights of five bars.
///
/// The bars share one rhythm instead of swinging on their own, which is what makes them look like music.
/// Sixteen bars of four beats take more than half a minute, so nobody sees the end meet the start.
public enum WaveScore {
    public static let barCount = 5
    public static let beatsPerMinute = 108.0
    public static let stepsPerBeat = 8

    private static let beats = 64

    /// Seconds between two neighbouring heights.
    public static let stepDuration = 60 / beatsPerMinute / Double(stepsPerBeat)
    public static let duration = Double(beats * stepsPerBeat) * stepDuration

    /// Heights from 0 to 1, one row for every bar of the wave.
    /// The first height is repeated at the end, so the last one has something to move to.
    public static let levels: [[Double]] = compose(seed: 0x4252_4F56)

    /// How high a bar stands some time into the tune.
    public static func level(of bar: Int, at time: Double) -> Double {
        let place = time.truncatingRemainder(dividingBy: duration) / stepDuration
        let index = Int(place)
        let row = levels[bar]
        return row[index] + (row[index + 1] - row[index]) * (place - Double(index))
    }

    private struct Voice {
        /// What is left of a note after one step.
        var release: Double
        /// How much of the drum is heard in this bar as well.
        var drum: Double
    }

    private static let voices = [
        Voice(release: 0.86, drum: 0.30),
        Voice(release: 0.76, drum: 1.00),
        Voice(release: 0.80, drum: 0.45),
        Voice(release: 0.84, drum: 0.25),
        Voice(release: 0.64, drum: 0.10)
    ]

    static func compose(seed: UInt64) -> [[Double]] {
        var dice = SplitMix(state: seed)
        let count = beats * stepsPerBeat
        let half = stepsPerBeat / 2
        var hits = [[Double]](repeating: [Double](repeating: 0, count: count), count: barCount)
        var drums = [Double](repeating: 0, count: count)

        var note = 0.6
        for step in stride(from: 0, to: count, by: half) {
            let beat = step / stepsPerBeat
            let isOnBeat = step % stepsPerBeat == 0
            // A quieter part in the middle, as a bridge in a song
            let isBridge = (32..<40).contains(beat)
            let energy = isBridge ? 0.62 : beat < 16 ? 0.86 : 1

            if isOnBeat, beat % 2 == 0, !isBridge { drums[step] = 0.95 }
            if !isOnBeat, beat % 4 == 3, dice.next() < 0.5 { drums[step] = 0.7 }
            if isOnBeat, beat % 2 == 1 { hits[2][step] = 0.9 * energy }

            hits[4][step] = (isOnBeat ? 0.45 : 0.72) * energy * (0.85 + 0.3 * dice.next())
            if dice.next() < 0.3 { hits[4][step + half / 2] = 0.42 * energy }

            // The tune wanders in small steps and sometimes takes a breath
            note = min(max(note + (dice.next() - 0.5) * 0.7, 0.35), 1)
            if dice.next() < 0.72 { hits[3][step] = note * energy }
            if beat % 8 != 7, dice.next() < 0.6 { hits[0][step] = (0.45 + 0.5 * dice.next()) * energy }
        }

        return (0..<barCount).map { bar in
            let voice = voices[bar]
            var level = 0.0
            var row = [Double](repeating: 0, count: count)
            // The second time around the end already sounds into the start
            for step in 0..<(2 * count) {
                let place = step % count
                level = max(hits[bar][place], drums[place] * voice.drum, level * voice.release, 0.08)
                // The bars are only 16 points high, so the quiet notes get a bit more than their share
                row[place] = pow(min(level, 1), 0.65)
            }
            return row + [row[0]]
        }
    }

    /// Always the same numbers, so the tune can be tested.
    private struct SplitMix {
        var state: UInt64

        mutating func next() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
        }
    }
}
