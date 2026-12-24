import LiveNotchCore
import SwiftUI

/// Short things on top of the island: indicators and notices.
struct OverlayContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            switch content.overlay {
            case .hud(let hud): IndicatorWings(hud: hud)
            case .alert(let kind): NoticeContent(kind: kind).id(kind)
            // A peek has a place of its own, see LineContent
            case .peek, nil: EmptyView()
            }
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

/// The same things under an open card.
struct RowContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        switch content.row {
        case .hud(let hud): IndicatorRow(hud: hud)
        case .alert(let kind): NoticeRow(kind: kind).id(kind)
        case .peek, nil: EmptyView()
        }
    }
}
