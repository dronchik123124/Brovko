import BrovkoCore
import SwiftUI

/// The indicator of a closed island: a picture on the left of the camera, a bar on the right.
struct IndicatorWings: View {
    let hud: HUD
    @Environment(IslandContent.self) private var content

    /// Half of the stretch, so the content stays in the middle of its side.
    private static let share = 0.5

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 3) {
                IndicatorPicture(hud: hud)
                if content.look(of: hud).showsPercent { IndicatorPercent(hud: hud) }
            }
            .frame(maxWidth: .infinity)
            .offset(x: min(content.stretch, 0) * Self.share)
            Color.clear.frame(width: content.camera.width)
            IndicatorBar(level: content.level, look: content.look(of: hud))
                .frame(width: 50, height: 6)
                .frame(maxWidth: .infinity)
                .offset(x: max(content.stretch, 0) * Self.share)
        }
        .frame(height: content.camera.height)
        .indicatorAccessibility(hud)
    }
}

/// The same under an open card, where there is room for a long bar.
struct IndicatorRow: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        if let hud = content.row {
            HStack(spacing: 10) {
                IndicatorPicture(hud: hud)
                IndicatorBar(level: content.level, look: content.look(of: hud)).frame(height: 6)
                if content.look(of: hud).showsPercent {
                    IndicatorPercent(hud: hud).frame(width: 34, alignment: .trailing)
                }
            }
            .padding(.horizontal, 26)
            .padding(.bottom, 10)
            .frame(maxHeight: .infinity)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
            .indicatorAccessibility(hud)
        }
    }
}

private struct IndicatorPicture: View {
    let hud: HUD

    var body: some View {
        Image(systemName: hud.symbol)
            .font(.system(size: 14, weight: .semibold))
            // The waves of the speaker come and go, and the picture should not shake because of them
            .frame(width: 22)
    }
}

private struct IndicatorPercent: View {
    let hud: HUD

    var body: some View {
        Text(verbatim: "\(hud.percent)%")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .fixedSize()
    }
}

struct IndicatorBar: View {
    /// A bouncy spring may go a little past the ends.
    let level: Double
    let look: IndicatorLook

    var body: some View {
        GeometryReader { space in
            Capsule()
                .fill(.white.opacity(0.22))
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(paint)
                        .frame(width: space.size.width)
                        .mask(alignment: .leading) {
                            Capsule().frame(width: space.size.width * min(max(level, 0), 1))
                        }
                }
                .clipShape(Capsule())
        }
    }

    private var paint: AnyShapeStyle {
        switch look.style {
        case .monochrome: AnyShapeStyle(.white)
        case .colored: AnyShapeStyle(Color(look.colors.single))
        case .gradient:
            AnyShapeStyle(LinearGradient(
                colors: [Color(look.colors.start), Color(look.colors.end)], startPoint: .leading, endPoint: .trailing
            ))
        }
    }
}

extension Color {
    init(_ color: BarColor) {
        self.init(.sRGB, red: color.red, green: color.green, blue: color.blue)
    }
}

private extension View {
    func indicatorAccessibility(_ hud: HUD) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(localized: hud.title)
            .accessibilityValue(Text(Double(hud.percent) / 100, format: .percent.precision(.fractionLength(0))))
    }
}

private extension HUD {
    var title: LocalizedStringResource {
        switch kind {
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .keyboardLight: "Keyboard brightness"
        }
    }
}
