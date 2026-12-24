import AppKit
import LiveNotchCore
import SwiftUI

/// The open card: what plays, how far it is and the buttons this player understands.
struct MusicCard: View {
    @Environment(IslandContent.self) private var content
    @Environment(MusicModel.self) private var music

    var body: some View {
        if let now = music.now {
            VStack(spacing: 0) {
                header(now)
                if now.hasSlider { TrackSlider(now: now).padding(.top, 8) }
                Spacer(minLength: 0)
                controls(now)
                if !now.hasSlider { Spacer(minLength: 0) }
            }
            .padding(.top, 4)
            .padding(.bottom, 10)
            .padding(.horizontal, 24)
            .onAppear { music.refresh() }
        }
    }

    private func header(_ now: NowPlaying) -> some View {
        HStack(spacing: 12) {
            Button {
                music.openPlayer()
                content.close()
            } label: {
                CoverView(side: 54, radius: 11).contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(localized: "Show the player")
            VStack(alignment: .leading, spacing: 1) {
                MarqueeText(text: music.title, size: 15, weight: .semibold)
                if !now.artist.isEmpty { MarqueeText(text: now.artist, size: 13, weight: .medium, opacity: 0.6) }
            }
            WaveBars(isPlaying: now.isPlaying, tint: music.tint, wave: music.wave)
        }
    }

    private func controls(_ now: NowPlaying) -> some View {
        HStack(spacing: 14) {
            extra(now)
                .frame(width: 34, height: 34)
                // The picture lines up with the cover, the place to click stays larger
                .offset(x: -8)
            Spacer(minLength: 0)
            TransportButtons(now: now)
            Spacer(minLength: 0)
            OutputButton().offset(x: 8)
        }
        .frame(height: 40)
    }

    @ViewBuilder
    private func extra(_ now: NowPlaying) -> some View {
        switch now.extraButton(music.settings.extraButton) {
        case .shuffle:
            toggle("shuffle", isOn: (now.shuffle ?? .off) != .off) { music.press(.changeShuffle) }.accessibilityLabel(localized: "Shuffle")
        case .repeats:
            toggle(now.repeats == .track ? "repeat.1" : "repeat", isOn: (now.repeats ?? .off) != .off) { music.press(.changeRepeat) }
                .accessibilityLabel(localized: "Repeat")
        case .favorite:
            let isFavorite = music.isFavorite == true
            toggle(isFavorite ? "star.fill" : "star", isOn: isFavorite) { music.setFavorite(!isFavorite) }
                .accessibilityLabel(localized: "Favorite")
        case .copyLink:
            toggle(music.copying == nil ? "link" : music.copying == .done ? "checkmark" : "exclamationmark", isOn: music.copying == .done) {
                music.copyLink()
            }
            .accessibilityLabel(localized: "Copy link")
        case nil: Color.clear
        }
    }

    private func toggle(_ symbol: String, isOn: Bool, press: @escaping () -> Void) -> some View {
        Button(action: press) { SmallIcon(symbol: symbol, color: isOn ? Color(music.tint) : .white.opacity(0.5)) }
            .buttonStyle(.pressable)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// The buttons this player understands right now.
struct TransportButtons: View {
    @Environment(MusicModel.self) private var music
    let now: NowPlaying
    var spacing = 14.0
    var scale = 1.0

    var body: some View {
        HStack(spacing: spacing) {
            if now.can(.previous) {
                button("backward.fill", size: 17, .previous).accessibilityLabel(localized: "Previous track")
            }
            if let command = now.playPauseCommand {
                button(now.isPlaying ? "pause.fill" : "play.fill", size: 25, command)
                    .accessibilityLabel(localized: now.isPlaying ? "Pause" : "Play")
            }
            if now.can(.next) {
                button("forward.fill", size: 17, .next).accessibilityLabel(localized: "Next track")
            }
        }
    }

    private func button(_ symbol: String, size: Double, _ command: MediaCommand) -> some View {
        Button { music.press(command) } label: {
            Image(systemName: symbol)
                .font(.system(size: size * scale, weight: .semibold))
                .frame(width: 44, height: 40 * scale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

private struct SmallIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 34, height: 34)
            .contentShape(Rectangle())
    }
}

/// Shows where the sound goes and lets it go somewhere else.
private struct OutputButton: View {
    @Environment(IslandContent.self) private var content
    @Environment(MusicModel.self) private var music
    @Environment(Localizer.self) private var localizer
    @State private var place = MenuPlace()

    var body: some View {
        Button {
            // The pointer goes to the menu, which is outside of the card
            content.isHeld = true
            place.open(OutputMenu(outputs: music.outputs, localizer: localizer))
            content.isHeld = false
        } label: {
            SmallIcon(symbol: music.outputs.current?.symbol ?? "speaker.wave.2.fill", color: .white.opacity(0.5))
        }
        .buttonStyle(.pressable)
        .disabled(!music.canChooseOutput)
        .background(MenuAnchor(place: place))
        .accessibilityLabel(localized: "Sound output")
        .accessibilityValue(Text(verbatim: music.outputs.current?.name ?? ""))
    }
}
