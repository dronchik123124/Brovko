import BrovkoCore
import SwiftUI

/// The closed island while something goes on: one picture on each side of the camera.
struct CompactContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        Group {
            #if DEBUG
            if let kind = content.compact { SampleCompact(kind: kind) }
            #endif
        }
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}

struct NoticeContent: View {
    let overlay: Overlay?

    var body: some View {
        #if DEBUG
        SampleNotice(overlay: overlay)
        #endif
    }
}

struct ActivityCard: View {
    let kind: ActivityKind

    var body: some View {
        #if DEBUG
        SampleCard(kind: kind)
        #endif
    }
}
