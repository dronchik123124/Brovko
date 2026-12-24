import LiveNotchCore
import SwiftUI

/// Music on the left and the calendar on the right.
struct DuoCard: View {
    var body: some View {
        HStack(spacing: 16) {
            DuoMusic().frame(maxWidth: .infinity)
            Capsule().fill(.white.opacity(0.12)).frame(width: 1).padding(.vertical, 6)
            DuoCalendar().frame(maxWidth: .infinity)
        }
        .padding(.top, 4)
        .padding(.bottom, 12)
        .padding(.horizontal, 24)
    }
}

private struct DuoMusic: View {
    @Environment(IslandContent.self) private var content
    @Environment(MusicModel.self) private var music

    var body: some View {
        if let now = music.now {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    Button {
                        music.openPlayer()
                        content.close()
                    } label: {
                        CoverView(side: 46, radius: 10).contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(localized: "Show the player")
                    VStack(alignment: .leading, spacing: 1) {
                        MarqueeText(text: music.title, size: 13, weight: .semibold)
                        if !now.artist.isEmpty { MarqueeText(text: now.artist, size: 12, weight: .medium, opacity: 0.6) }
                    }
                }
                TransportButtons(now: now, spacing: 4, scale: 0.85)
            }
            .frame(maxHeight: .infinity)
            .onAppear { music.refresh() }
        }
    }
}

private struct DuoCalendar: View {
    @Environment(CalendarModel.self) private var calendar
    @Environment(Localizer.self) private var localizer

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let date = max(timeline.date, .now)
            VStack(alignment: .leading, spacing: 8) {
                Text(date, format: .dateTime.weekday(.wide).day().month(.wide).locale(localizer.locale))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.45))
                ForEach(calendar.listed) { row($0, at: date) }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func row(_ event: CalendarEvent, at date: Date) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(event.color).frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: calendar.title(of: event, in: localizer)).font(.system(size: 12, weight: .semibold))
                Text(verbatim: [event.day(at: date, in: localizer), event.clock(event.start, in: localizer)].compactMap(\.self).joined(separator: " \u{00B7} "))
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .accessibilityElement(children: .combine)
    }
}
