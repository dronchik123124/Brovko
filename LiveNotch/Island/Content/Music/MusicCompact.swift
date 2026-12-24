import LiveNotchCore
import SwiftUI

/// The closed island while music plays: the cover on the left of the camera, the wave on the right.
struct MusicCompact: View {
    @Environment(IslandContent.self) private var content
    @Environment(MusicModel.self) private var music
    @Environment(NoticeModel.self) private var notices

    var body: some View {
        HStack(spacing: 0) {
            CoverView(side: 22, radius: 6).frame(maxWidth: .infinity)
            Color.clear.frame(width: content.camera.width)
            Group {
                if let mode = notices.focusOverWave {
                    FocusGlyph(symbol: notices.symbol(for: mode), isOn: true)
                } else if music.settings.showsCompactWave {
                    WaveBars(isPlaying: music.now?.isPlaying == true, tint: music.tint, wave: music.wave)
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(height: content.camera.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [music.title, music.now?.artist ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")))
    }
}

/// The name of a new track under the closed island.
struct MusicLine: View {
    @Environment(MusicModel.self) private var music

    var body: some View {
        if let now = music.now {
            // One text, so that a long title pushes the artist out whole and leaves no piece of a letter
            (Text(verbatim: music.title).fontWeight(.semibold) + artist(now.artist))
                .font(.system(size: 12))
                .lineLimit(1)
                .padding(.horizontal, 20)
                .padding(.bottom, 5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func artist(_ name: String) -> Text {
        Text(verbatim: name.isEmpty ? "" : "\u{2002}" + name).fontWeight(.medium).foregroundStyle(.white.opacity(0.6))
    }
}

extension MusicModel {
    var tint: BarColor { face.cover?.tint ?? CoverColor.plain }
}
