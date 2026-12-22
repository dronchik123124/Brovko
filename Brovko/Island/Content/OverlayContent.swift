import BrovkoCore
import SwiftUI

/// Short things on top of the island: indicators and notices.
struct OverlayContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            switch content.overlay {
            case .hud(let hud): IndicatorWings(hud: hud)
            case .alert, .peek: NoticeContent(overlay: content.overlay)
            case nil: EmptyView()
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}
