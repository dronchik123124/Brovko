import AppKit
import LiveNotchCore
import SwiftUI

struct FocusPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(NoticeModel.self) private var notices
    @Environment(Localizer.self) private var localizer

    private static let systemPage = URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension")

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow(
                "Focus notices", note: "The island tells for a moment when a Focus turns on or off.",
                demo: .focusOn, isOn: $settings.preferences.focus.isOn
            )
        }
        if settings.preferences.focus.isOn {
            connection
            events($settings.preferences.focus)
            quiet($settings.preferences.focus)
            NoticeLook(kind: .focus, duration: $settings.preferences.focus.duration, range: FocusSettings.durationRange)
        }
    }

    private var connection: some View {
        SettingsCard("Connection") {
            StatusRow(text: "macOS tells Live Notch only about a Focus that has its filter. Open each Focus you use, choose Add Filter, then Live Notch, and pick a mode.") {
                Button { Self.systemPage.map { _ = NSWorkspace.shared.open($0) } } label: { LText("Open") }
            }
            if let mode = notices.focus {
                RowDivider()
                StatusRow(text: "On now: \(mode.title(in: localizer))", symbol: mode.kind.symbol)
            }
        }
    }

    private func events(_ focus: Binding<FocusSettings>) -> some View {
        SettingsCard("What to tell") {
            ToggleRow("Turned on", note: "Shows which Focus has just begun.", demo: .focusOn, isOn: focus.tellsOn)
            RowDivider()
            ToggleRow("Turned off", note: "Tells that the Focus is over and notifications come through again.", demo: .focusOff, isOn: focus.tellsOff)
            RowDivider()
            ToggleRow("Mode name", note: "Turn it off when other people can see your screen.", demo: .focusName, isOn: focus.showsName)
            RowDivider()
            ToggleRow("Sound when Sleep turns on", isOn: Binding(
                get: { focus.wrappedValue.soundsSleep },
                set: { isOn in
                    focus.wrappedValue.soundsSleep = isOn
                    if isOn { FocusCenter.playSleep() }
                }
            ))
        }
    }

    private func quiet(_ focus: Binding<FocusSettings>) -> some View {
        SettingsCard("During a Focus") {
            ToggleRow("Battery notices", isOn: focus.allowsBattery)
            RowDivider()
            ToggleRow("Device notices", isOn: focus.allowsDevices)
            RowDivider()
            ToggleRow("Calendar notices", isOn: focus.allowsCalendar)
            RowDivider()
            ToggleRow(
                "News from Agent Sessions",
                note: "Without it a session that waits for you stays in the island, but there is no line under it and no sound.",
                isOn: focus.allowsAgents
            )
            RowDivider()
            ToggleRow("Mode icon instead of the wave", note: "While music plays, the closed island shows the Focus in place of the small wave.", demo: .focusWave, isOn: focus.replacesWave)
        }
    }
}
