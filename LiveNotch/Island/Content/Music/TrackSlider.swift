import LiveNotchCore
import SwiftUI

/// How far the track is. It can be dragged when the player is able to jump.
struct TrackSlider: View {
    let now: NowPlaying

    @Environment(IslandContent.self) private var content
    @Environment(MusicModel.self) private var music
    /// Goes back by itself when the drag is interrupted, unlike the end of the gesture, which is then never told.
    @GestureState private var isDragged = false

    /// Often enough for a bar this long, where a second is a point or two.
    private static let tick = 0.5

    var body: some View {
        TimelineView(.animation(minimumInterval: Self.tick, paused: !now.isPlaying || music.scrubber.isHeld)) { _ in
            let length = now.duration ?? 0
            let seconds = min(music.seconds ?? 0, length)
            HStack(spacing: 8) {
                time(TrackTime.text(seconds), .leading)
                bar(share: length > 0 ? seconds / length : 0, length: length)
                // Rounded down like the other one, so that both change in the same moment
                time("-" + TrackTime.text(length.rounded(.down) - seconds.rounded(.down)), .trailing)
            }
        }
        .frame(height: 14)
        .onChange(of: isDragged) { _, isDragged in
            content.isHeld = isDragged
            if !isDragged { music.cancelDrag() }
        }
        .onDisappear {
            content.isHeld = false
            music.cancelDrag()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(localized: "Position in the track")
        .accessibilityValue(Text(verbatim: TrackTime.text(music.seconds ?? 0)))
    }

    private func time(_ text: String, _ side: Alignment) -> some View {
        Text(verbatim: text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.6))
            .fixedSize()
            .frame(minWidth: 34, alignment: side)
    }

    private func bar(share: Double, length: Double) -> some View {
        GeometryReader { space in
            let width = space.size.width
            Capsule()
                .fill(.white.opacity(0.22))
                .overlay {
                    Rectangle()
                        .fill(IndicatorLook(style: music.settings.slider, colors: BarColors(around: music.tint)).paint)
                        .mask(alignment: .leading) { Rectangle().frame(width: width * share) }
                }
                .clipShape(Capsule())
                .frame(height: isDragged ? 8 : 5)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(drag(width: width, length: length), isEnabled: now.can(.seek))
        }
    }

    private func drag(width: Double, length: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isDragged) { _, isDragged, _ in isDragged = true }
            .onChanged { music.drag(to: length * min(max($0.location.x / max(width, 1), 0), 1)) }
            .onEnded { _ in music.drop() }
    }
}
