import BrovkoCore
import SwiftUI

struct CardContent: View {
    @Environment(IslandContent.self) private var content

    var body: some View {
        if content.isCardShown {
            Group {
                if let activity = content.cardActivity {
                    ActivityCard(kind: activity)
                } else {
                    IdleCard()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { content.clicked() }
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
        }
    }
}

/// What the card shows when nothing is going on.
struct IdleCard: View {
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
