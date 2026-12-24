/// Finds the color of a cover that looks good on black.
public enum CoverColor {
    private static let hues = 24
    /// Below this a cover counts as black and white.
    private static let faint = 0.12
    /// For a cover without a color of its own, and for no cover at all.
    public static let plain = BarColor(red: 0.92, green: 0.92, blue: 0.94)

    /// - Parameter pixels: a small copy of the cover, red, green, blue and one more byte for every pixel.
    public static func pick(from pixels: [UInt8]) -> BarColor {
        var weight = [Double](repeating: 0, count: hues)
        var sums = [SIMD3<Double>](repeating: .zero, count: hues)
        for index in stride(from: 0, to: pixels.count - 3, by: 4) {
            let color = SIMD3(Double(pixels[index]), Double(pixels[index + 1]), Double(pixels[index + 2])) / 255
            let high = color.max(), spread = high - color.min()
            // Vivid and bright pixels speak louder than a large dark background
            guard high > 0.15, spread / high > 0.2 else { continue }
            let vote = spread * spread / high
            let place = Int(hue(of: color, high: high, spread: spread) * Double(hues)) % hues
            weight[place] += vote
            sums[place] += color * vote
        }

        // A hue on the border of two groups should not lose to a smaller one that lies in the middle
        let scores = (0..<hues).map { weight[$0] + (weight[($0 + 1) % hues] + weight[($0 + hues - 1) % hues]) / 2 }
        let total = weight.reduce(0, +), count = Double(max(pixels.count / 4, 1))
        guard total / count > faint * faint, let best = scores.indices.max(by: { scores[$0] < scores[$1] }), weight[best] > 0 else {
            return plain
        }
        return brighten(sums[best] / weight[best])
    }

    /// The same hue, bright enough for thin bars on black.
    private static func brighten(_ color: SIMD3<Double>) -> BarColor {
        var color = color / color.max()
        let light = 0.2126 * color.x + 0.7152 * color.y + 0.0722 * color.z
        let wanted = 0.42
        if light < wanted { color += (SIMD3(repeating: 1) - color) * ((wanted - light) / (1 - light)) }
        return BarColor(red: color.x, green: color.y, blue: color.z)
    }

    private static func hue(of color: SIMD3<Double>, high: Double, spread: Double) -> Double {
        let sector = switch high {
        case color.x: (color.y - color.z) / spread
        case color.y: (color.z - color.x) / spread + 2
        default: (color.x - color.y) / spread + 4
        }
        return ((sector / 6) + 1).truncatingRemainder(dividingBy: 1)
    }
}
