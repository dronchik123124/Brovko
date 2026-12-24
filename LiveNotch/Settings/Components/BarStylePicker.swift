import LiveNotchCore
import SwiftUI

/// The three looks of an indicator bar, drawn the way they appear on the notch, and the colours for them.
struct BarStylePicker: View {
    @Environment(Localizer.self) private var localizer
    @Binding var settings: IndicatorSettings

    var body: some View {
        HStack(spacing: 8) {
            ForEach(BarStyle.allCases, id: \.self) { style in
                ChoiceTile(title(of: style), isChosen: settings.style == style) {
                    settings.style = style
                } picture: {
                    IndicatorBar(level: 0.62, look: IndicatorLook(style: style, colors: settings.colors))
                        .frame(width: 58, height: 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.black)
                }
            }
        }
        .padding(10)

        switch settings.style {
        case .monochrome: EmptyView()
        case .colored:
            RowDivider()
            row("Color", $settings.colors.single)
        case .gradient:
            RowDivider()
            row("Start color", $settings.colors.start)
            RowDivider()
            row("End color", $settings.colors.end)
        }
    }

    private func title(of style: BarStyle) -> LocalizedStringResource {
        switch style {
        case .monochrome: "Monochrome"
        case .colored: "Colored"
        case .gradient: "Gradient"
        }
    }

    private func row(_ title: LocalizedStringResource, _ color: Binding<BarColor>) -> some View {
        SettingsRow(title) {
            ColorPicker(selection: Binding { Color(color.wrappedValue) } set: { color.wrappedValue = BarColor($0) }, supportsOpacity: false) {
                Text(verbatim: localizer(title))
            }
            .labelsHidden()
        }
    }
}

private extension BarColor {
    init(_ color: Color) {
        // NSColor.white is a gray and has no red to ask for
        let color = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        self.init(red: color.redComponent, green: color.greenComponent, blue: color.blueComponent)
    }
}
