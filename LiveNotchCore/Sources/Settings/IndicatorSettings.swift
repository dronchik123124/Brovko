public enum BarStyle: String, CaseIterable, Codable, Sendable {
    case monochrome
    case colored
    case gradient
}

public struct BarColor: Codable, Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// - Parameter gray: 0 for black and 1 for white.
    func mixed(with gray: Double, by share: Double) -> BarColor {
        BarColor(red: red + (gray - red) * share, green: green + (gray - green) * share, blue: blue + (gray - blue) * share)
    }

    mutating func clamp() {
        red = red.clamped(to: 0...1)
        green = green.clamped(to: 0...1)
        blue = blue.clamped(to: 0...1)
    }
}

/// The colours a person picked. All of them are kept, so trying another style never loses a choice.
public struct BarColors: Codable, Equatable, Sendable {
    public var single: BarColor
    public var start: BarColor
    public var end: BarColor

    public init(single: BarColor, start: BarColor, end: BarColor) {
        self.single = single
        self.start = start
        self.end = end
    }

    /// Every colour comes from one, the way the slider of a track takes them from its cover.
    public init(around color: BarColor) {
        self.init(single: color, start: color.mixed(with: 0, by: 0.35), end: color.mixed(with: 1, by: 0.35))
    }

    static let volume = BarColors(
        single: BarColor(red: 0.98, green: 0.42, blue: 0.62),
        start: BarColor(red: 0.42, green: 0.80, blue: 1), end: BarColor(red: 0.98, green: 0.42, blue: 0.62)
    )
    static let brightness = BarColors(
        single: BarColor(red: 1, green: 0.80, blue: 0.27),
        start: BarColor(red: 1, green: 0.52, blue: 0.25), end: BarColor(red: 1, green: 0.88, blue: 0.42)
    )
}

/// What the drawing of an indicator needs to know.
public struct IndicatorLook: Equatable, Sendable {
    public var style: BarStyle
    public var colors: BarColors
    public var showsPercent: Bool

    public init(style: BarStyle, colors: BarColors, showsPercent: Bool = false) {
        self.style = style
        self.colors = colors
        self.showsPercent = showsPercent
    }
}

/// How one indicator looks and whether it takes the place of the one from macOS.
public struct IndicatorSettings: Codable, Equatable, Sendable {
    public static let durationRange: ClosedRange<Double> = 0.5...5

    public var isOn = true
    public var replacesSystem = false
    public var duration = 1.5
    public var showsPercent = false
    public var style = BarStyle.monochrome
    public var colors: BarColors

    init(colors: BarColors) { self.colors = colors }

    public var look: IndicatorLook { IndicatorLook(style: style, colors: colors, showsPercent: showsPercent) }

    mutating func clamp() {
        duration = duration.clamped(to: Self.durationRange)
        colors.single.clamp()
        colors.start.clamp()
        colors.end.clamp()
    }
}
