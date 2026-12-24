import LiveNotchCore
import SwiftUI

/// What plays, on the lock screen.
struct LockPlayer: View {
    @Environment(MusicModel.self) private var music

    var body: some View {
        if let now = music.now {
            HStack(spacing: 12) {
                CoverView(side: 58, radius: 12)
                VStack(alignment: .leading, spacing: 1) {
                    MarqueeText(text: music.title, size: 15, weight: .semibold)
                    if !now.artist.isEmpty { MarqueeText(text: now.artist, size: 13, weight: .medium, opacity: 0.6) }
                }
                TransportButtons(now: now, spacing: 0)
            }
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(width: LockLayout.size.width, height: LockLayout.size.height)
            .background(.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
        }
    }
}
