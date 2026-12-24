import AppKit
import LiveNotchCore
import SwiftUI

struct CalendarPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(CalendarModel.self) private var calendar

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow(
                "Calendar", note: "The next event comes into the island before it starts. Live Notch only reads the calendars of this Mac, nothing leaves it.",
                isOn: Binding(
                    get: { settings.preferences.calendar.isOn },
                    set: { isOn in
                        settings.preferences.calendar.isOn = isOn
                        if isOn, calendar.access == .notAsked { calendar.grant() }
                    }
                )
            )
            if settings.preferences.calendar.isOn, calendar.access != .allowed {
                RowDivider()
                StatusRow(text: "Live Notch may not see your events yet. macOS calls this full access to calendars.", isTrouble: true) {
                    Button(action: calendar.grant) { LText("Grant") }
                }
            }
        }
        .onAppear(perform: calendar.check)
        // The person comes back from System Settings
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in calendar.check() }

        if settings.preferences.calendar.isOn {
            time($settings.preferences.calendar)
            events($settings.preferences.calendar)
            if !calendar.calendars.isEmpty { calendars($settings.preferences.calendar.skipped) }
            NoticeLook(kind: .calendar, duration: $settings.preferences.calendar.duration, range: CalendarSettings.durationRange)
        }
    }

    private func time(_ calendar: Binding<CalendarSettings>) -> some View {
        SettingsCard("In the island") {
            SliderRow(
                "Before the start", value: calendar.lead, in: CalendarSettings.leadRange, step: 5, dots: 12,
                text: "\(Int(calendar.wrappedValue.lead)) min"
            )
            RowDivider()
            SliderRow(
                "After the start", value: calendar.stay, in: CalendarSettings.stayRange, step: 5, dots: 12,
                text: "\(Int(calendar.wrappedValue.stay)) min"
            )
            RowDivider()
            ToggleRow("Event names", note: "Turn them off when other people can see your screen.", isOn: calendar.showsTitles)
        }
    }

    private func events(_ calendar: Binding<CalendarSettings>) -> some View {
        SettingsCard("What to tell") {
            ToggleRow("An event is coming", isOn: calendar.tellsSoon)
            RowDivider()
            ToggleRow("An event starts", isOn: calendar.tellsStart)
        }
    }

    private func calendars(_ skipped: Binding<[String]>) -> some View {
        SettingsCard("Calendars") {
            ForEach(calendar.calendars) { info in
                if info.id != calendar.calendars.first?.id { RowDivider() }
                CalendarRow(info: info, isOn: Binding(
                    get: { !skipped.wrappedValue.contains(info.id) },
                    set: { isOn in
                        skipped.wrappedValue.removeAll { $0 == info.id }
                        if !isOn { skipped.wrappedValue.append(info.id) }
                    }
                ))
            }
        }
    }
}

/// Names of calendars are not texts of Live Notch, so they stay as they are in every language.
private struct CalendarRow: View {
    let info: CalendarInfo
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(red: info.tint.red, green: info.tint.green, blue: info.tint.blue)).frame(width: 9, height: 9)
            Text(verbatim: info.title).font(.system(size: 13))
            Text(verbatim: info.account).font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Toggle(isOn: $isOn) { Text(verbatim: info.title) }.labelsHidden().toggleStyle(.switch)
        }
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(minHeight: 42)
    }
}
