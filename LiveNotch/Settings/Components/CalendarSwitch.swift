import LiveNotchCore
import SwiftUI

/// The switch of the calendar. macOS asks for access only after somebody turns it on.
struct CalendarSwitch: View {
    @Environment(AppSettings.self) private var settings
    @Environment(CalendarModel.self) private var calendar

    var body: some View {
        ToggleRow(
            "Calendar", note: "The next event comes into the island before it starts. Live Notch only reads the calendars of this Mac, nothing leaves it.",
            demo: .calendar, isOn: Binding(
                get: { settings.preferences.calendar.isOn },
                set: { isOn in
                    settings.preferences.calendar.isOn = isOn
                    if isOn, calendar.access == .notAsked { calendar.grant() }
                }
            )
        )
        .onAppear(perform: calendar.check)
        // The person comes back from System Settings
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in calendar.check() }
        if settings.preferences.calendar.isOn, calendar.access != .allowed {
            RowDivider()
            StatusRow(text: "Live Notch may not see your events yet. macOS calls this full access to calendars.", isTrouble: true) {
                Button(action: calendar.grant) { LText("Grant") }
            }
        }
    }
}
