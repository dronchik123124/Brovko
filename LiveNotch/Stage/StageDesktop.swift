import LiveNotchCore
import SwiftUI

/// Everything on the drawn screen behind the island: the wallpaper, the menu bar and the windows some settings are about.
struct StageDesktop: View {
    let player: StagePlayer
    let scale: CGFloat

    private var isFilled: Bool { player.scene == .fullscreen || player.scene == .video }
    private var bar: CGFloat { 32 * scale }

    var body: some View {
        ZStack(alignment: .top) {
            StageWallpaper(isDark: player.script.toggle == .outline)
            StageMenuBar(height: bar).opacity(player.scene == .missionControl ? 0 : 1)
            windows
            if let hud = player.system { SystemIndicator(hud: hud).transition(.opacity.combined(with: .offset(y: -4))) }
            if let photo = player.photo { StagePhoto(photo: photo).id(photo.number) }
        }
    }

    @ViewBuilder
    private var windows: some View {
        switch player.script.scene {
        case .fullscreen: filling { StagePage() }
        case .video: filling { StageMovie() }
        case .missionControl:
            let isSpread = player.scene == .missionControl
            Color.black.opacity(isSpread ? 0.35 : 0)
            ZStack {
                StageWindow { StageMovie() }
                    .frame(width: 130, height: 84)
                    .scaleEffect(isSpread ? 0.62 : 1)
                    .offset(x: isSpread ? 98 : 52, y: isSpread ? 74 : 70)
                StageWindow { StagePage() }
                    .frame(width: 130, height: 84)
                    .scaleEffect(isSpread ? 0.62 : 1)
                    .offset(x: isSpread ? -98 : -46, y: isSpread ? 74 : 62)
                StageWindow { StageSongPage() }
                    .frame(width: 116, height: 78)
                    .scaleEffect(isSpread ? 0.68 : 1)
                    .offset(x: 0, y: isSpread ? 74 : 88)
            }
        case .player:
            if player.scene == .player {
                StageWindow { StageSongPage() }
                    .frame(width: 178, height: 96)
                    .offset(y: 42)
                    .transition(.scale(scale: 0.86).combined(with: .opacity))
            }
        case .desktop, nil: EmptyView()
        }
    }

    /// A window that grows until it covers the desktop. macOS leaves a black strip beside the camera then.
    private func filling(@ViewBuilder _ page: () -> some View) -> some View {
        StageWindow(isFilled: isFilled, content: page)
            .padding(.top, isFilled ? bar : 52)
            .padding(.horizontal, isFilled ? 0 : 66)
            .padding(.bottom, isFilled ? 0 : -14)
            .background(alignment: .top) { Color.black.frame(height: bar + 1).opacity(isFilled ? 1 : 0) }
    }
}

struct StageWallpaper: View {
    var isDark = false

    var body: some View {
        if isDark {
            // Black on black, so only the outline shows where the island is
            LinearGradient(colors: [Color(white: 0.01), Color(red: 0.07, green: 0.07, blue: 0.11)], startPoint: .top, endPoint: .bottom)
        } else {
            LinearGradient(
                colors: [Color(red: 0.25, green: 0.33, blue: 0.78), Color(red: 0.62, green: 0.44, blue: 0.86), Color(red: 0.99, green: 0.66, blue: 0.52)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            .overlay {
                GeometryReader { place in
                    let side = place.size.width
                    Ellipse()
                        .fill(Color(red: 0.36, green: 0.72, blue: 0.96).opacity(0.75))
                        .frame(width: side * 0.8, height: side * 0.4)
                        .blur(radius: side * 0.11)
                        .position(x: side * 0.12, y: place.size.height * 0.95)
                    Ellipse()
                        .fill(Color(red: 1, green: 0.52, blue: 0.62).opacity(0.7))
                        .frame(width: side * 0.6, height: side * 0.34)
                        .blur(radius: side * 0.11)
                        .position(x: side * 0.86, y: place.size.height * 0.2)
                }
            }
        }
    }
}

/// Shapes instead of words: nobody has to read them, and they need no translation.
struct StageMenuBar: View {
    let height: CGFloat

    var body: some View {
        HStack(spacing: height * 0.32) {
            Circle().frame(width: height * 0.36, height: height * 0.36)
            ForEach([1.5, 0.9, 1.1, 0.8], id: \.self) { length in
                Capsule().frame(width: height * length, height: height * 0.2).opacity(length == 1.5 ? 1 : 0.75)
            }
            Spacer()
            Group {
                Image(systemName: "battery.75percent")
                Image(systemName: "wifi")
                Image(systemName: "switch.2")
            }
            .font(.system(size: height * 0.42, weight: .medium))
            Capsule().frame(width: height * 1.5, height: height * 0.2)
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, height * 0.5)
        .frame(height: height)
    }
}

struct StageWindow<Content: View>: View {
    var isFilled = false
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            if !isFilled {
                HStack(spacing: 4) {
                    Circle().fill(Color(red: 1, green: 0.38, blue: 0.35))
                    Circle().fill(Color(red: 1, green: 0.75, blue: 0.25))
                    Circle().fill(Color(red: 0.25, green: 0.80, blue: 0.32))
                    Spacer()
                }
                .frame(height: 5)
                .padding(6)
                .background(Color(white: 0.92))
            }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .clipShape(RoundedRectangle(cornerRadius: isFilled ? 0 : 7, style: .continuous))
        .shadow(color: .black.opacity(isFilled ? 0 : 0.3), radius: 8, y: 4)
    }
}

struct StagePage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule().fill(Color(white: 0.35)).frame(width: 66, height: 6)
            ForEach([0.95, 0.88, 0.97, 0.6], id: \.self) { length in
                GeometryReader { place in Capsule().fill(Color(white: 0.8)).frame(width: place.size.width * length) }.frame(height: 4)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.white)
    }
}

struct StageMovie: View {
    var body: some View {
        GeometryReader { place in
            let size = place.size
            ZStack {
                LinearGradient(colors: [Color(red: 0.06, green: 0.10, blue: 0.24), Color(red: 0.80, green: 0.36, blue: 0.34)], startPoint: .top, endPoint: .bottom)
                Circle().fill(Color(red: 1, green: 0.84, blue: 0.62)).frame(width: size.height * 0.3).position(x: size.width * 0.7, y: size.height * 0.5)
                Path { path in
                    path.move(to: CGPoint(x: 0, y: size.height * 0.8))
                    path.addLine(to: CGPoint(x: size.width * 0.24, y: size.height * 0.42))
                    path.addLine(to: CGPoint(x: size.width * 0.43, y: size.height * 0.72))
                    path.addLine(to: CGPoint(x: size.width * 0.6, y: size.height * 0.52))
                    path.addLine(to: CGPoint(x: size.width, y: size.height * 0.86))
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.addLine(to: CGPoint(x: 0, y: size.height))
                }
                .fill(Color(red: 0.07, green: 0.05, blue: 0.13))
                VStack {
                    Spacer()
                    Capsule().fill(.white.opacity(0.35)).frame(height: 3)
                        .overlay(alignment: .leading) { Capsule().fill(.white).frame(width: size.width * 0.34, height: 3) }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 9)
                }
            }
        }
    }
}

private struct StageSongPage: View {
    var body: some View {
        HStack(spacing: 10) {
            if let cover = StageSong.all[0].cover {
                Image(decorative: cover.image, scale: 1).resizable().aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 5))
            }
            VStack(alignment: .leading, spacing: 6) {
                Capsule().fill(Color(white: 0.3)).frame(width: 52, height: 6)
                Capsule().fill(Color(white: 0.75)).frame(width: 38, height: 4)
                HStack(spacing: 6) {
                    ForEach(["backward.fill", "pause.fill", "forward.fill"], id: \.self) { Image(systemName: $0) }
                }
                .font(.system(size: 9))
                .foregroundStyle(Color(white: 0.3))
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }
}

/// The indicator of macOS in the corner, the one that goes away when Live Notch takes the keys.
private struct SystemIndicator: View {
    let hud: HUD

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: hud.kind == .volume ? "speaker.wave.2.fill" : "sun.max.fill").font(.system(size: 9))
            Capsule().fill(.black.opacity(0.18)).frame(width: 62, height: 4)
                .overlay(alignment: .leading) { Capsule().frame(width: 62 * hud.level, height: 4) }
        }
        .foregroundStyle(.black.opacity(0.75))
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(.white.opacity(0.82), in: Capsule())
        .shadow(color: .black.opacity(0.2), radius: 5, y: 2)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, 30)
        .padding(.trailing, 8)
    }
}

/// The flash of a screenshot and the small picture that is left of it in the corner.
private struct StagePhoto: View {
    let photo: StagePlayer.Photo
    @State private var isFlashing = true

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.white.opacity(isFlashing ? 0.75 : 0)
            ZStack(alignment: .top) {
                StageWallpaper()
                UnevenRoundedRectangle(bottomLeadingRadius: 3, bottomTrailingRadius: 3).fill(.black)
                    .frame(width: photo.hasIsland ? 42 : 27, height: 7)
                    .overlay {
                        if photo.hasIsland {
                            HStack {
                                RoundedRectangle(cornerRadius: 1).fill(.orange).frame(width: 4, height: 4)
                                Spacer()
                                Image(systemName: "waveform").font(.system(size: 4)).foregroundStyle(.orange)
                            }
                            .padding(.horizontal, 2.5)
                        }
                    }
            }
            .frame(width: 92, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(.white, lineWidth: 2) }
            .shadow(color: .black.opacity(0.35), radius: 6, y: 3)
            .padding(9)
            .transition(.identity)
        }
        .transition(.asymmetric(insertion: .identity, removal: .offset(x: 110)))
        .onAppear { withAnimation(.easeOut(duration: 0.4)) { isFlashing = false } }
    }
}
