import Accelerate
import Foundation

/// Turns sound into the heights of the bars.
///
/// Everything it needs is allocated in `init`. `feed` runs on the audio queue and only does arithmetic there.
public final class WaveAnalyzer {
    /// Where one bar ends and the next one begins, in hertz.
    private static let edges: [Double] = [40, 150, 400, 1200, 4000, 12000]
    /// Music gets quieter towards the high notes, and without this the right bars would hardly move.
    private static let lift: [Float] = [0, 2, 5, 9, 14]
    /// From a dot to a full bar, in decibels.
    private static let range: Float = 24
    /// Anything below this counts as silence.
    private static let floor: Float = -62
    /// A bar compares itself with its own loudest moment, but not with one much quieter than the whole song.
    private static let spread: Float = 14

    /// The window covers about 20 ms at any sample rate, otherwise the two low bars would melt into one at 96 kHz.
    private let order: vDSP_Length
    private let size, hop: Int
    private let setup: FFTSetup
    private let window, history, windowed, real, imaginary, power: UnsafeMutablePointer<Float>
    private let first, count: [Int]
    private let attack, release, forget: Float

    private var filled = 0
    private var levels = SIMD8<Float>()
    private var peaks = SIMD8<Float>(repeating: WaveAnalyzer.floor + WaveAnalyzer.range)
    private let sampleRate: Double
    private var silentFrames = 0
    private var frames = 0
    private var hasHeard = false

    public init?(sampleRate: Double) {
        guard sampleRate >= 8000, sampleRate <= 768_000 else { return nil }
        let order = vDSP_Length(10 + log2(sampleRate / 48000).rounded())
        guard let setup = vDSP_create_fftsetup(order, FFTRadix(kFFTRadix2)) else { return nil }
        let size = 1 << Int(order)
        self.order = order
        self.size = size
        hop = size / 2
        self.setup = setup
        self.sampleRate = sampleRate
        func buffer(_ count: Int) -> UnsafeMutablePointer<Float> {
            let buffer = UnsafeMutablePointer<Float>.allocate(capacity: count)
            buffer.initialize(repeating: 0, count: count)
            return buffer
        }
        window = buffer(size)
        history = buffer(size)
        windowed = buffer(size)
        real = buffer(size / 2)
        imaginary = buffer(size / 2)
        power = buffer(size / 2)
        vDSP_hann_window(window, vDSP_Length(size), Int32(vDSP_HANN_NORM))

        let bin = sampleRate / Double(size)
        let borders = Self.edges.map { min(max(Int(($0 / bin).rounded()), 1), size / 2) }
        first = Array(borders.dropLast())
        count = zip(borders, borders.dropFirst()).map { max($1 - $0, 0) }

        let step = Double(hop) / sampleRate
        attack = Float(1 - exp(-step / 0.012))
        release = Float(1 - exp(-step / 0.13))
        // The loudest moment fades from memory, so a quiet song after a loud one still fills the bars
        forget = Float(2.5 * step)
    }

    deinit {
        vDSP_destroy_fftsetup(setup)
        for buffer in [window, history, windowed, real, imaginary, power] { buffer.deallocate() }
    }

    /// - Returns: what to show now, or nil when there are not enough new samples yet.
    public func feed(_ samples: UnsafePointer<Float>, count: Int, stride: Int = 1) -> WaveSnapshot? {
        guard count > 0, stride > 0 else { return nil }
        var loudest: Float = 0
        vDSP_maxmgv(samples, stride, &loudest, vDSP_Length(count))
        frames += count
        if loudest > 0 {
            silentFrames = 0
            hasHeard = true
        } else {
            silentFrames += count
        }

        var used = 0
        var isNew = false
        while used < count {
            let part = min(count - used, size - filled)
            var one: Float = 1
            vDSP_vsmul(samples + used * stride, stride, &one, history + filled, 1, vDSP_Length(part))
            used += part
            filled += part
            guard filled == size else { break }
            analyze()
            isNew = true
            memmove(history, history + hop, (size - hop) * MemoryLayout<Float>.stride)
            filled = size - hop
        }
        guard isNew else { return nil }
        return WaveSnapshot(
            levels: levels, heardSeconds: Double(frames) / sampleRate,
            silentSeconds: Double(silentFrames) / sampleRate, hasHeard: hasHeard
        )
    }

    private func analyze() {
        let half = vDSP_Length(size / 2)
        vDSP_vmul(history, 1, window, 1, windowed, 1, vDSP_Length(size))
        var split = DSPSplitComplex(realp: real, imagp: imaginary)
        windowed.withMemoryRebound(to: DSPComplex.self, capacity: size / 2) {
            vDSP_ctoz($0, 2, &split, 1, half)
        }
        vDSP_fft_zrip(setup, &split, 1, order, FFTDirection(FFT_FORWARD))
        // The first pair holds the constant part and the highest frequency, neither is needed
        real[0] = 0
        imaginary[0] = 0
        vDSP_zvmags(&split, 1, power, 1, half)

        var decibels = SIMD8<Float>(repeating: Self.floor)
        for bar in 0..<WaveScore.barCount where count[bar] > 0 {
            var sum: Float = 0
            vDSP_sve(power + first[bar], 1, &sum, vDSP_Length(count[bar]))
            // A full scale tone comes out of this transform with the magnitude of the window size
            let loudness = 10 * log10(sum / Float(size * size) + 1e-12) + Self.lift[bar]
            decibels[bar] = max(loudness, Self.floor)
        }

        var top = Self.floor
        for bar in 0..<WaveScore.barCount { top = max(top, decibels[bar], peaks[bar] - forget) }
        for bar in 0..<WaveScore.barCount {
            peaks[bar] = max(decibels[bar], peaks[bar] - forget, top - Self.spread, Self.floor + Self.range)
            let target = min(max((decibels[bar] - peaks[bar] + Self.range) / Self.range, 0), 1)
            levels[bar] += (target - levels[bar]) * (target > levels[bar] ? attack : release)
        }
    }
}
