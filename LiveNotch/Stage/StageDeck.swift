import LiveNotchCore
import SwiftUI

/// What the hands do while the island moves.
struct StageDeck: View {
    let player: StagePlayer
    let title: LocalizedStringResource

    var body: some View {
        VStack(spacing: 0) {
            if player.script.hasFingers {
                StageTrackpad(fingers: player.fingers, taps: player.taps)
                    .frame(width: 128, height: 66)
                    .padding(.vertical, 9)
            } else if let key = player.script.key {
                StageKey(kind: key, isDown: player.isKeyDown).padding(.vertical, 9)
            }
            if player.script.toggle != nil {
                if player.script.hasFingers || player.script.key != nil { Divider().opacity(0.6) }
                HStack {
                    LText(title).font(.system(size: 12)).lineLimit(1)
                    Spacer(minLength: 10)
                    Toggle(isOn: .constant(player.isSwitchOn)) { EmptyView() }
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.small)
                }
                .padding(.horizontal, 12)
                .frame(height: 34)
            }
        }
        .frame(maxWidth: .infinity)
        .background(.primary.opacity(0.05))
    }
}

/// One color for everything the fingers do. The accent of macOS may be gray, and gray on gray says nothing.
private let touch = Color(red: 0.33, green: 0.55, blue: 1)

struct StageTrackpad: View {
    let fingers: StagePlayer.Fingers
    let taps: Int

    var body: some View {
        GeometryReader { place in
            let size = place.size
            let side = size.height * 0.23
            let isAcross = fingers.direction == .left || fingers.direction == .right
            let sign: CGFloat = fingers.direction == .down || fingers.direction == .right ? 1 : -1
            let reach = isAcross ? size.width * 0.24 : size.height * 0.22
            let shift = sign * reach * (2 * fingers.way - 1)
            ZStack {
                RoundedRectangle(cornerRadius: size.height * 0.16, style: .continuous)
                    .fill(.primary.opacity(0.06))
                    .strokeBorder(.primary.opacity(0.18))
                ForEach([-1.0, 1.0], id: \.self) { finger in
                    StageTrail(length: 2 * reach * fingers.way, width: side * 0.8, direction: fingers.direction)
                        .offset(x: finger * side * 0.75, y: 0)
                        .offset(x: isAcross ? -sign * reach : 0, y: isAcross ? 0 : -sign * reach)
                        .opacity(fingers.isDown ? 1 : 0)
                    Circle()
                        .fill(touch.gradient)
                        .strokeBorder(.white.opacity(0.8), lineWidth: 1)
                        .frame(width: side, height: side)
                        .scaleEffect(fingers.isDown ? 1 : 1.5)
                        .opacity(fingers.isDown ? 1 : 0)
                        .offset(x: finger * side * 0.75 + (isAcross ? shift : 0), y: isAcross ? 0 : shift)
                }
                if taps > 0 { StageRing().id(taps).frame(width: size.height * 0.8) }
            }
        }
    }
}

/// The way a finger has already gone. It begins where the finger has landed.
private struct StageTrail: View {
    let length: CGFloat
    let width: CGFloat
    let direction: SwipeDirection

    var body: some View {
        let isAcross = direction == .left || direction == .right
        let isForward = direction == .right || direction == .down
        Capsule()
            .fill(LinearGradient(
                colors: [touch.opacity(0), touch.opacity(0.5)],
                startPoint: isAcross ? (isForward ? .leading : .trailing) : (isForward ? .top : .bottom),
                endPoint: isAcross ? (isForward ? .trailing : .leading) : (isForward ? .bottom : .top)
            ))
            .frame(width: isAcross ? length + width : width, height: isAcross ? width : length + width)
            .offset(x: isAcross ? (isForward ? length : -length) / 2 : 0, y: isAcross ? 0 : (isForward ? length : -length) / 2)
    }
}

/// The light tap of the trackpad, which can only be felt.
private struct StageRing: View {
    @State private var isGrown = false

    var body: some View {
        Circle()
            .stroke(touch, lineWidth: 2)
            .scaleEffect(isGrown ? 1.15 : 0.3)
            .opacity(isGrown ? 0 : 0.8)
            .onAppear { withAnimation(.easeOut(duration: 0.5)) { isGrown = true } }
    }
}

struct StageKey: View {
    let kind: HUD.Kind
    let isDown: Bool

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white.opacity(0.92))
            .frame(width: 46, height: 40)
            .background(Color(white: isDown ? 0.24 : 0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(.white.opacity(0.14)) }
            .shadow(color: .black.opacity(isDown ? 0.1 : 0.35), radius: isDown ? 1 : 2.5, y: isDown ? 0 : 2)
            .scaleEffect(isDown ? 0.93 : 1)
            .offset(y: isDown ? 1 : 0)
    }

    private var symbol: String {
        switch kind {
        case .volume: "speaker.wave.3.fill"
        case .brightness: "sun.max.fill"
        case .keyboardLight: "light.max"
        }
    }
}
