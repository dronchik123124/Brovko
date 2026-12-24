import LiveNotchCore
import SwiftUI

/// The closed island around an event: the calendar on the left of the camera, the minutes on the right.
struct CalendarCompact: View {
    @Environment(IslandContent.self) private var content
    @Environment(CalendarModel.self) private var calendar
    @Environment(Localizer.self) private var localizer

    var body: some View {
        if let event = calendar.shown {
            HStack(spacing: 0) {
                EventTile(event: event, side: 22).frame(maxWidth: .infinity)
                Color.clear.frame(width: content.camera.width)
                TimelineView(.everyMinute) { timeline in
                    EventCountdown(event: event, date: max(timeline.date, .now))
                }
                .frame(maxWidth: .infinity)
            }
            .frame(height: content.camera.height)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(Text(verbatim: calendar.title(of: event, in: localizer)))
        }
    }
}

/// The open card: the event, the way into its call, and what comes after it. Between events it is about the next one.
struct CalendarCard: View {
    @Environment(IslandContent.self) private var content
    @Environment(CalendarModel.self) private var calendar
    @Environment(Localizer.self) private var localizer

    var body: some View {
        if let event = calendar.listed.first {
            VStack(spacing: 10) {
                HStack(spacing: 12) {
                    EventTile(event: event, side: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: calendar.title(of: event, in: localizer)).font(.system(size: 14, weight: .semibold))
                        TimelineView(.everyMinute) { timeline in
                            let day = event.day(at: max(timeline.date, .now), in: localizer).map { $0 + " \u{00B7} " } ?? ""
                            // With a long button beside it there is no room for the end
                            ViewThatFits(in: .horizontal) {
                                Text(verbatim: day + event.hours(in: localizer))
                                Text(verbatim: day + event.clock(event.start, in: localizer))
                            }
                            .font(.system(size: 12, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    if event.link != nil, event.id == calendar.joinable { join(event) }
                }
                if let next = calendar.listed.dropFirst().first { following(next) }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
            .frame(maxHeight: .infinity)
        }
    }

    private func join(_ event: CalendarEvent) -> some View {
        Button {
            calendar.join(event)
            content.close()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "video.fill").font(.system(size: 10, weight: .bold))
                LText("Join").font(.system(size: 12, weight: .semibold))
            }
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(.green.opacity(0.85), in: Capsule())
            .fixedSize()
        }
        .buttonStyle(.pressable)
    }

    private func following(_ event: CalendarEvent) -> some View {
        HStack(spacing: 6) {
            Circle().fill(event.color).frame(width: 6, height: 6)
            LText("Next").foregroundStyle(.white.opacity(0.45))
            Text(verbatim: event.clock(event.start, in: localizer)).monospacedDigit().foregroundStyle(.white.opacity(0.6))
            Text(verbatim: calendar.title(of: event, in: localizer)).foregroundStyle(.white.opacity(0.85))
            Spacer(minLength: 0)
        }
        .font(.system(size: 12, weight: .medium))
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// A square in the color of the calendar.
struct EventTile: View {
    let event: CalendarEvent
    let side: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.27, style: .continuous)
            .fill(event.color.gradient)
            .frame(width: side, height: side)
            .overlay {
                Image(systemName: event.link == nil ? "calendar" : "video.fill")
                    .font(.system(size: side * 0.45, weight: .semibold))
                    .foregroundStyle(event.isPale ? .black.opacity(0.75) : .white)
            }
            .accessibilityHidden(true)
    }
}

struct EventCountdown: View {
    @Environment(Localizer.self) private var localizer
    let event: CalendarEvent
    let date: Date

    var body: some View {
        Text(verbatim: event.minutesLeft(at: date.timeIntervalSince1970).map { localizer("\($0) min") } ?? localizer("Now"))
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText(countsDown: true))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}

@MainActor
extension CalendarEvent {
    var color: Color { Color(red: tint.red, green: tint.green, blue: tint.blue) }

    /// A yellow calendar would swallow a white picture.
    var isPale: Bool { 0.299 * tint.red + 0.587 * tint.green + 0.114 * tint.blue > 0.7 }

    func clock(_ time: Double, in localizer: Localizer) -> String {
        Date(timeIntervalSince1970: time).formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: localizer.locale))
    }

    func hours(in localizer: Localizer) -> String { "\(clock(start, in: localizer)) - \(clock(end, in: localizer))" }

    /// How far away it is. Nothing for an event later today, because its hours say enough.
    func day(at date: Date, in localizer: Localizer) -> String? {
        switch distance(at: date.timeIntervalSince1970) {
        case .now: localizer("Now")
        case .minutes(let minutes): localizer("in \(minutes) min")
        case .today: nil
        case .tomorrow: localizer("Tomorrow")
        }
    }
}
