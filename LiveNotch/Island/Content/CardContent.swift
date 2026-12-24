import LiveNotchCore
import SwiftUI

struct CardContent: View {
    @Environment(IslandContent.self) private var content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let page = content.page {
            let size = content.cardSize
            ZStack(alignment: .top) {
                PageContent(page: page)
                    .frame(width: size.width, height: size.height)
                    .id(page)
                    .transition(turning)
            }
            .frame(width: size.width, height: size.height, alignment: .top)
            .contentShape(Rectangle())
            .onTapGesture { content.clicked() }
            .overlay(alignment: .trailing) {
                // The clock is no page of its own, so from there even a single one needs its dot
                if content.pages.contains(where: { $0 != page }) { PageDots(pages: content.pages, page: page) }
            }
            .animation(.easeInOut(duration: Motion.fade), value: page)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
        }
    }

    /// The pages go down like the fingers that turn them.
    private var turning: AnyTransition {
        let distance: CGFloat = reduceMotion ? 0 : 16
        return .asymmetric(
            insertion: .offset(y: -distance).combined(with: .opacity),
            // Leaves faster than the next one comes, or two texts lie on top of each other
            removal: .offset(y: distance).combined(with: .opacity).animation(.easeOut(duration: Motion.fade / 2))
        )
    }
}

/// One dot for each page along the edge of the card. A click is the way for a mouse that cannot swipe.
private struct PageDots: View {
    @Environment(IslandContent.self) private var content
    let pages: [CardPage]
    let page: CardPage

    var body: some View {
        VStack(spacing: 0) {
            ForEach(pages, id: \.self) { item in
                let isShown = item == page
                // The open card stays where it is, so the question calls from its dot
                let isCalling = content.isAwaited && item == .activity(.agentSessions)
                Button { content.turn(item) } label: {
                    Capsule()
                        .fill(isCalling ? .orange : .white.opacity(isShown ? 0.9 : 0.3))
                        .frame(width: 5, height: isShown ? 12 : 5)
                        .frame(width: 18, height: isShown ? 20 : 16)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(localized: item.title)
                .accessibilityAddTraits(isShown ? .isSelected : [])
            }
        }
        .animation(.easeInOut(duration: Motion.fade), value: page)
    }
}

private extension CardPage {
    var title: LocalizedStringResource {
        switch self {
        case .clock: "Date and time"
        case .activity(.nowPlaying): "Now Playing"
        case .activity(.agentSessions): "Agent Sessions"
        case .activity(.calendar): "Calendar"
        case .duo: "Duo"
        }
    }
}

/// What the card shows when there is nothing else.
struct ClockCard: View {
    @Environment(IslandContent.self) private var content
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 12) {
            TimelineView(.everyMinute) { timeline in
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeline.date, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute().locale(locale))
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(timeline.date, format: .dateTime.weekday(.wide).day().month(.wide).locale(locale))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
            Spacer(minLength: 0)
            Button(action: content.openSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 38, height: 38)
                    .background(.white.opacity(0.12), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(localized: "Settings")
        }
        .padding(.leading, 26)
        .padding(.trailing, 22)
        .padding(.bottom, 6)
    }
}

struct PressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let motion = Motion(reduceMotion: reduceMotion)
        let spring = motion.spring(for: .press)
        configuration.label
            .scaleEffect(configuration.isPressed ? motion.pressedScale : 1)
            .opacity(configuration.isPressed ? motion.pressedOpacity : 1)
            .animation(.interpolatingSpring(duration: spring.duration, bounce: spring.bounce), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
