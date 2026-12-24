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
            Color.clear.overlay { IntroductionSky() }.accessibilityHidden(true)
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
