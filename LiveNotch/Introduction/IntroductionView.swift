import LiveNotchCore
import SwiftUI

struct IntroductionView: View {
    static let size = CGSize(width: 840, height: 590)
    /// The place under the top edge that belongs to the notch.
    private static let stage: CGFloat = 206

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isForward = true
    let introduction: Introduction
    let finish: () -> Void
    let close: () -> Void

    private var page: Introduction.Page { introduction.page }

    var body: some View {
        ZStack(alignment: .top) {
            // The lights are larger than the window and must not stretch it
            Color.clear.overlay { IntroductionSky() }
            content
                .id(page)
                .transition(turning)
                .padding(.top, page == .setup ? 118 : Self.stage)
                .padding(.bottom, 78)
            stage
            controls.frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .clipped()
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
    }

    private var stage: some View {
        ZStack(alignment: .top) {
            NotchFace(isAwake: page == .hello || page == .ready, pointer: page == .ready ? CGPoint(x: 0, y: -300) : introduction.pointer, isHappy: page == .ready)
            StageIslandView(island: introduction.player.island, isLive: page == .gestures)
            StagePointer(player: introduction.player)
                .opacity(page == .life && introduction.player.place != .away ? 1 : 0)
                .allowsHitTesting(false)
        }
        .frame(height: Self.stage)
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .hello: HelloPage()
        case .life: LifePage(introduction: introduction)
        case .gestures: GesturesPage(introduction: introduction)
        case .setup: SetupPage(introduction: introduction)
        case .ready: ReadyPage()
        }
    }

    private var controls: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(Introduction.Page.allCases, id: \.self) { item in
                    Capsule()
                        .fill(.white.opacity(item == page ? 0.95 : 0.32))
                        .frame(width: item == page ? 20 : 7, height: 7)
                }
            }
            .accessibilityHidden(true)
            HStack {
                if page == .hello {
                    Button(action: close) { LText("Skip") }.buttonStyle(QuietButton())
                } else {
                    Button { turn(by: -1) } label: { LText("Back") }.buttonStyle(QuietButton())
                }
                Spacer()
                Button(action: goOn) { LText(next) }
                    .buttonStyle(BrightButton())
                    .keyboardShortcut(.defaultAction)
            }
            // Escape closes it from any page
            Button(action: close) { EmptyView() }
                .keyboardShortcut(.cancelAction)
                .buttonStyle(.plain)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 30)
        .padding(.bottom, 26)
    }

    private var next: LocalizedStringResource {
        switch page {
        case .hello: "Show me"
        case .ready: "Start"
        default: "Continue"
        }
    }

    private var turning: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let shift: CGFloat = isForward ? 46 : -46
        return .asymmetric(insertion: .offset(x: shift).combined(with: .opacity), removal: .offset(x: -shift).combined(with: .opacity))
    }

    private func goOn() { page == .ready ? finish() : turn(by: 1) }

    private func turn(by step: Int) {
        guard let next = Introduction.Page(rawValue: page.rawValue + step) else { return }
        isForward = step > 0
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.5, bounce: 0.12)) { introduction.turn(to: next) }
    }
}

/// Bright where the notch hangs, so that the black shape stands out, and dark under the words. The lights are gradients
/// and not blurred shapes, so moving them costs almost nothing.
private struct IntroductionSky: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAway = false

    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Color(red: 0.34, green: 0.38, blue: 0.95), location: 0), .init(color: Color(red: 0.40, green: 0.26, blue: 0.78), location: 0.3),
                    .init(color: Color(red: 0.15, green: 0.10, blue: 0.36), location: 0.62), .init(color: Color(red: 0.07, green: 0.05, blue: 0.19), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            light(Color(red: 0.30, green: 0.74, blue: 1), size: 620, from: CGPoint(x: -330, y: -250), to: CGPoint(x: -210, y: -190))
            light(Color(red: 1, green: 0.50, blue: 0.62), size: 680, from: CGPoint(x: 350, y: -260), to: CGPoint(x: 230, y: -210))
            light(Color(red: 1, green: 0.72, blue: 0.44), size: 380, from: CGPoint(x: 250, y: -330), to: CGPoint(x: 370, y: -240))
            light(Color(red: 0.42, green: 0.30, blue: 1), size: 720, from: CGPoint(x: -240, y: 330), to: CGPoint(x: 160, y: 380))
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) { isAway = true }
        }
        .accessibilityHidden(true)
    }

    private func light(_ color: Color, size: CGFloat, from: CGPoint, to: CGPoint) -> some View {
        RadialGradient(colors: [color.opacity(0.62), color.opacity(0)], center: .center, startRadius: 0, endRadius: size / 2)
            .frame(width: size, height: size)
            .offset(x: isAway ? to.x : from.x, y: isAway ? to.y : from.y)
    }
}

struct StagePointer: View {
    let player: StagePlayer

    var body: some View {
        Image(nsImage: NSCursor.arrow.image)
            .scaleEffect(player.isPressed ? 0.84 : 1)
            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1)
            .offset(offset)
    }

    private var offset: CGSize {
        switch player.place {
        case .away: CGSize(width: 190, height: 190)
        case .notch: CGSize(width: 36, height: 13)
        case .card: CGSize(width: 88, height: 126)
        }
    }
}

struct BrightButton: ButtonStyle {
    @State private var isPointed = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Color(red: 0.13, green: 0.08, blue: 0.32))
            .padding(.horizontal, 24)
            .frame(minWidth: 112, minHeight: 38)
            .background(.white.opacity(isPointed ? 1 : 0.92), in: Capsule())
            .shadow(color: .white.opacity(isPointed ? 0.35 : 0.15), radius: isPointed ? 14 : 8)
            .scaleEffect(configuration.isPressed ? 0.96 : isPointed ? 1.03 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.3), value: isPointed)
            .animation(.spring(duration: 0.2, bounce: 0.3), value: configuration.isPressed)
            .contentShape(Capsule())
            .onHover { isPointed = $0 }
    }
}

struct QuietButton: ButtonStyle {
    @State private var isPointed = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(.white.opacity(configuration.isPressed ? 0.5 : isPointed ? 0.95 : 0.7))
            .frame(minHeight: 38)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .onHover { isPointed = $0 }
    }
}
