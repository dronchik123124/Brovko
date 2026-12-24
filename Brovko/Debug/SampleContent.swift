#if DEBUG
import BrovkoCore
import SwiftUI

// Stand-ins for the activities that do not exist yet, so their motion can be tried before their content is ready.

extension ActivityKind {
    var sampleSymbol: String {
        switch self {
        case .agentSessions: "pawprint.fill"
        case .nowPlaying: "music.note"
        case .calendar: "calendar"
        }
    }

    var sampleTint: Color {
        switch self {
        case .agentSessions: .orange
        case .nowPlaying: .pink
        case .calendar: .red
        }
    }
}

struct SampleCompact: View {
    let kind: ActivityKind
    @Environment(IslandContent.self) private var content

    var body: some View {
        HStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(kind.sampleTint.gradient)
                .frame(width: 22, height: 22)
                .overlay { Image(systemName: kind.sampleSymbol).font(.system(size: 11, weight: .bold)) }
                .frame(maxWidth: .infinity)
            Color.clear.frame(width: content.camera.width)
            Image(systemName: "waveform")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(kind.sampleTint)
                .frame(maxWidth: .infinity)
        }
    }
}

struct SampleNotice: View {
    let overlay: Overlay?
    @Environment(IslandContent.self) private var content

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: content.camera.height)
            Text(verbatim: overlay == .peek(.nowPlaying) ? "Sample track - Sample artist" : "Sample notice")
                .font(.system(size: 12, weight: .semibold))
                .frame(maxHeight: .infinity)
                .padding(.bottom, 5)
        }
    }
}

struct SampleCard: View {
    let kind: ActivityKind

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(kind.sampleTint.gradient)
                .frame(width: 64, height: 64)
                .overlay { Image(systemName: kind.sampleSymbol).font(.system(size: 28, weight: .bold)) }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: kind.rawValue).font(.system(size: 15, weight: .semibold))
                Text(verbatim: "Sample card").font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 8)
    }
}
#endif
