import BrovkoCore
import SwiftUI

/// Short things on top of the island: indicators and notices.
struct OverlayContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            switch content.overlay {
            case .hud(let hud): HUDContent(hud: hud)
            case .alert, .peek: NoticeContent(overlay: content.overlay)
            case nil: EmptyView()
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

struct HUDContent: View {
    let hud: HUD
    @Environment(IslandContent.self) private var content

    private static let barWidth: CGFloat = 50

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: hud.symbol)
                .font(.system(size: 14, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(maxWidth: .infinity)
            Color.clear.frame(width: content.camera.width)
            Capsule()
                .fill(.white.opacity(0.22))
                .overlay(alignment: .leading) {
                    Capsule().fill(.white).frame(width: Self.barWidth * min(max(content.level, 0), 1))
                }
                .clipShape(Capsule())
                .frame(width: Self.barWidth, height: 6)
                .frame(maxWidth: .infinity)
        }
        .frame(height: content.camera.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(localized: title)
        .accessibilityValue(Text(hud.level, format: .percent.precision(.fractionLength(0))))
    }

    private var title: LocalizedStringResource {
        switch hud.kind {
        case .volume: "Volume"
        case .brightness: "Brightness"
        case .keyboardLight: "Keyboard brightness"
        }
    }
}
