import LiveNotchCore
import SwiftUI

private struct Headline: View {
    let title: LocalizedStringResource
    let text: LocalizedStringResource
    var size: CGFloat = 27

    var body: some View {
        VStack(spacing: 8) {
            LText(title)
                .font(.system(size: size, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            LText(text)
                .font(.system(size: 14.5))
                .foregroundStyle(.white.opacity(0.76))
                .frame(maxWidth: 560)
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct HelloPage: View {
    var body: some View {
        Headline(
            title: "Hi! I live in your notch.",
            text: "Live Notch turns the black gap at the top of the screen into a small island. It tells you what is going on and gets out of the way.",
            size: 38
        )
        .frame(maxHeight: .infinity)
    }
}

struct LifePage: View {
    let introduction: Introduction

    var body: some View {
        VStack(spacing: 26) {
            Headline(title: "Everything that matters right now", text: "Each of them comes out for a moment and goes back. Pick one.")
            HStack(spacing: 10) {
                ForEach(Tour.allCases, id: \.self) { tour in
                    TourButton(tour: tour, isChosen: introduction.tour == tour) { introduction.present(tour) }
                }
            }
            LText(introduction.tour.text)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 540, minHeight: 38, alignment: .top)
                .id(introduction.tour)
                .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.25), value: introduction.tour)
        .frame(maxHeight: .infinity)
    }
}

private struct TourButton: View {
    @State private var isPointed = false
    let tour: Tour
    let isChosen: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            VStack(spacing: 8) {
                PageIcon(page: tour.page, size: 46)
                    .scaleEffect(isChosen ? 1.08 : 1)
                    .shadow(color: tour.page.tint.opacity(isChosen ? 0.7 : 0), radius: 12, y: 3)
                LText(tour.title)
                    .font(.system(size: 12, weight: isChosen ? .semibold : .medium))
                    .foregroundStyle(.white.opacity(isChosen ? 1 : 0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(width: 96, height: 88)
            .background(.white.opacity(isChosen ? 0.14 : isPointed ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isPointed = $0 }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: isChosen)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private extension Tour {
    var page: SettingsPage {
        switch self {
        case .music: .nowPlaying
        case .volume: .sound
        case .battery: .battery
        case .devices: .connectivity
        case .calendar: .calendar
        case .sessions: .agentSessions
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .music: "Music"
        case .volume: "Volume"
        case .battery: "Battery"
        case .devices: "Headphones"
        case .calendar: "Calendar"
        case .sessions: "Agent Sessions"
        }
    }

    var text: LocalizedStringResource {
        switch self {
        case .music: "The cover and a small wave while something plays. Click it, and the controls come out."
        case .volume: "Volume and brightness on a thin bar beside the camera."
        case .battery: "The charger, the time until it is full and a warning before it runs out."
        case .devices: "Headphones, keyboards and mice come and go together with their charge."
        case .calendar: "Your next event a few minutes before it starts, with a button to join the call."
        case .sessions: "What your Claude Code sessions are busy with, and which of them waits for you."
        }
    }
}

struct GesturesPage: View {
    let introduction: Introduction

    private var isDone: Bool { introduction.lesson == nil }

    var body: some View {
        VStack(spacing: 18) {
            Headline(
                title: isDone ? "You know them all!" : "Five gestures and no buttons",
                text: "Put the pointer on the notch above and swipe with two fingers."
            )
            HStack(alignment: .top, spacing: 34) {
                VStack(spacing: 10) {
                    StageTrackpad(fingers: introduction.player.fingers, taps: introduction.player.taps)
                        .frame(width: 262, height: 160)
                    hint
                }
                VStack(spacing: 3) {
                    ForEach(Lesson.allCases, id: \.self) { lesson in
                        LessonRow(lesson: lesson, isNow: introduction.lesson == lesson, isLearned: introduction.learned.contains(lesson)) {
                            introduction.teach(lesson)
                        }
                    }
                }
                .frame(width: 330)
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.2), value: introduction.lesson)
        .animation(.spring(duration: 0.4, bounce: 0.35), value: introduction.learned)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// First the pointer, then the fingers: the line says which of the two is missing.
    private var hint: some View {
        let isPraise = introduction.lesson.map(introduction.learned.contains) ?? true
        return HStack(spacing: 7) {
            Image(systemName: isPraise ? "sparkles" : introduction.isPointerOnNotch ? "hand.draw.fill" : "arrow.up")
                .symbolEffect(.bounce, value: introduction.misses)
                .contentTransition(.symbolEffect(.replace))
                .accessibilityHidden(true)
            LText(isPraise ? "Well done" : !introduction.isYourTurn ? "See how it works" : introduction.isPointerOnNotch ? "Now swipe" : "Put the pointer on the notch")
                .contentTransition(.opacity)
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background(.white.opacity(introduction.isYourTurn ? 0.24 : 0.1), in: Capsule())
        .animation(.easeInOut(duration: 0.2), value: introduction.isPointerOnNotch)
        .animation(.easeInOut(duration: 0.2), value: introduction.isYourTurn)
    }
}

private struct LessonRow: View {
    @Environment(Localizer.self) private var localizer
    let lesson: Lesson
    let isNow: Bool
    let isLearned: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: 11) {
                ZStack {
                    Circle().fill(isLearned ? AnyShapeStyle(Color(red: 0.25, green: 0.80, blue: 0.48)) : AnyShapeStyle(.white.opacity(0.14)))
                    Image(systemName: isLearned ? "checkmark" : symbol)
                        .font(.system(size: 11, weight: .bold))
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 25, height: 25)
                VStack(alignment: .leading, spacing: 0) {
                    LText(title).font(.system(size: 13, weight: .semibold))
                    LText(text).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.68))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(.white.opacity(isNow ? 0.15 : 0), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .opacity(isNow || isLearned ? 1 : 0.6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isNow ? .isSelected : [])
        .accessibilityValue(isLearned ? localizer("Done") : "")
    }

    private var symbol: String {
        switch lesson {
        case .open: "arrow.down"
        case .close: "arrow.up"
        case .skip: "arrow.left.arrow.right"
        case .tuckAway: "arrow.up.to.line"
        case .bringBack: "arrow.right"
        }
    }

    private var title: LocalizedStringResource {
        switch lesson {
        case .open: "Swipe down"
        case .close: "Swipe up"
        case .skip: "Swipe left or right"
        case .tuckAway: "Swipe up on the closed island"
        case .bringBack: "Swipe right"
        }
    }

    private var text: LocalizedStringResource {
        switch lesson {
        case .open: "Opens the card. A click does the same."
        case .close: "Closes it again"
        case .skip: "The next track or the one before"
        case .tuckAway: "Hides it until something new happens"
        case .bringBack: "Brings it back when no music plays"
        }
    }
}

struct SetupPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(HookConnection.self) private var connection
    let introduction: Introduction

    private var replacesSystem: Bool { settings.preferences.volume.replacesSystem && settings.preferences.brightness.replacesSystem }

    var body: some View {
        @Bindable var settings = settings

        VStack(spacing: 16) {
            Headline(title: "A few things to decide", text: "Nothing here is final, all of it is in the settings too.")
            ScrollView {
                SettingsCard {
                    LoginRow()
                    RowDivider()
                    ToggleRow(
                        "Replace the indicators of macOS",
                        note: "Live Notch takes the volume and brightness keys, and the indicators of macOS stay away. It needs your permission for that.",
                        demo: .volumeKeys, isOn: Binding(
                            get: { replacesSystem },
                            set: { isOn in
                                settings.preferences.volume.replacesSystem = isOn
                                settings.preferences.brightness.replacesSystem = isOn
                            }
                        )
                    )
                    if settings.preferences.volume.replacesSystem || settings.preferences.brightness.replacesSystem { KeyAccessRow() }
                    RowDivider()
                    CalendarSwitch()
                    if connection.state != .missing, connection.state != .unknown {
                        RowDivider()
                        sessions
                    }
                    RowDivider()
                    ToggleRow(
                        "Look for new versions",
                        note: "Once a day Live Notch asks GitHub for the number of the newest version. It sends nothing about you or this Mac and never installs anything by itself.",
                        isOn: $settings.preferences.updates.isAutomatic
                    )
                }
                .padding(.bottom, 14)
            }
            .scrollIndicators(.automatic)
            .frame(width: 500)
        }
        .foregroundStyle(.white)
        .task { connection.check() }
        // The notch above shows what has just been turned on
        .onChange(of: replacesSystem) { _, isOn in if isOn { introduction.answer(.volume) } }
        .onChange(of: settings.preferences.calendar.isOn) { _, isOn in if isOn { introduction.answer(.calendar) } }
        .onChange(of: connection.isConnected) { _, isOn in if isOn { introduction.answer(.sessions) } }
        .sheet(isPresented: Binding(get: { connection.preview != nil }, set: { if !$0 { connection.cancel() } })) {
            if let preview = connection.preview { ConnectionAgreement(preview: preview).frame(width: 460).padding(6) }
        }
    }

    private var sessions: some View {
        SettingsRow(
            "Agent Sessions", note: "Shows the status of your Claude Code sessions: what they do, and when one of them waits for you.", demo: .sessions
        ) {
            if connection.isConnected {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(red: 0.30, green: 0.82, blue: 0.50))
            } else {
                Button(action: connection.prepare) { LText("Connect") }
            }
        }
    }
}

struct ReadyPage: View {
    @State private var isShining = false

    var body: some View {
        VStack(spacing: 26) {
            Headline(
                title: "That is all. See you up there!",
                text: "The settings are behind the icon with two eyes in the menu bar. This introduction waits on their last page.",
                size: 34
            )
            HStack(spacing: 15) {
                Image(systemName: "battery.75percent").opacity(0.55)
                Image(systemName: "wifi").opacity(0.55)
                Image(nsImage: NotchIcon.image())
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(.white.opacity(isShining ? 0 : 0.7), lineWidth: 1.5)
                            .scaleEffect(isShining ? 1.7 : 1)
                    }
                Image(systemName: "switch.2").opacity(0.55)
                Capsule().frame(width: 58, height: 6).opacity(0.45)
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(height: 46)
            .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityHidden(true)
        }
        .frame(maxHeight: .infinity)
        .onAppear { withAnimation(.easeOut(duration: 1.6).repeatCount(5, autoreverses: false)) { isShining = true } }
    }
}
