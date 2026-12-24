import LiveNotchCore
import SwiftUI

struct GeneralPage: View {
    @Environment(AppSettings.self) private var settings
    @State private var launchesAtLogin = LoginItem.isOn
    @State private var waitsForApproval = LoginItem.needsApproval

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow("Launch at login", isOn: $launchesAtLogin)
                .onChange(of: launchesAtLogin) { _, isOn in
                    guard isOn != LoginItem.isOn else { return }
                    LoginItem.turn(on: isOn)
                    readLoginItem()
                }
                // System Settings can change it as well
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    readLoginItem()
                }
            if waitsForApproval {
                SettingsRow("macOS is waiting for your approval") {
                    Button(action: LoginItem.openSystemSettings) { LText("Open") }
                }
                .foregroundStyle(.secondary)
            }
            RowDivider()
            ToggleRow("Hide in fullscreen", isOn: $settings.preferences.hideInFullscreen)
            RowDivider()
            if !settings.preferences.hideInFullscreen {
                ToggleRow(
                    "Hide in fullscreen video",
                    note: "Swipe right on the notch to bring the island back. Alerts and finished sessions still come out for a moment.",
                    isOn: $settings.preferences.hideInVideo
                )
                RowDivider()
            }
            ToggleRow("Hide in Mission Control", isOn: $settings.preferences.hideInMissionControl)
            RowDivider()
            ToggleRow(
                "Hide from screen capture",
                note: "Keeps the island out of screenshots and recordings. Some apps and macOS versions may ignore this, so do not rely on it to hide private things.",
                isOn: $settings.preferences.hideFromScreenCapture
            )
            RowDivider()
            ToggleRow(
                "Force simulated notch",
                note: "Draws a notch on displays that do not have one. Without it, those displays get a floating capsule that comes out when you touch the middle of the top edge.",
                isOn: $settings.preferences.forceDrawnNotch
            )
            RowDivider()
            SettingsRow("Display on") {
                OptionPicker("Display on", selection: $settings.preferences.display) { choice in
                    switch choice {
                    case .main: "Main display"
                    case .builtIn: "Built-in display"
                    case .pointer: "Display with the pointer"
                    case .all: "All displays"
                    }
                }
            }
            RowDivider()
            SettingsRow("Language") {
                OptionPicker("Language", selection: $settings.preferences.language) { language in
                    switch language {
                    case .system: "System"
                    case .english: "English"
                    case .ukrainian: "Українська"
                    }
                }
            }
        }

        SettingsCard("Behaviour") {
            ToggleRow(
                "Contrast outline",
                note: "A thin light line around the open card, so it stands out on a dark desktop.",
                isOn: $settings.preferences.contrastOutline
            )
            RowDivider()
            ToggleRow("Haptic feedback", isOn: $settings.preferences.hapticFeedback)
            RowDivider()
            ToggleRow(
                "Expand on hover",
                note: "Opens the card when the pointer rests on the notch, without a click.",
                isOn: $settings.preferences.expandOnHover
            )
            RowDivider()
            SettingsRow(
                "Idle activity",
                note: "What the card shows when nothing goes on, and its last page when something does. Duo puts music and the calendar side by side. With nothing to show you see the date and the time."
            ) {
                OptionPicker("Idle activity", selection: $settings.preferences.idle) { idle in
                    switch idle {
                    case .mostRecent: "Most recent"
                    case .nothing: "None"
                    case .playing: "Now Playing"
                    case .calendar: "Calendar"
                    case .duo: "Duo"
                    }
                }
            }
        }

        SettingsCard("Gestures") {
            ToggleRow(
                "Natural movement",
                note: "The island follows your fingers: swipe down to open. Turn it off to reverse the direction.",
                isOn: $settings.preferences.naturalSwipes
            )
            RowDivider()
            ToggleRow("Swipe to toggle open", isOn: $settings.preferences.swipeToToggle)
            RowDivider()
            ToggleRow(
                "Swipe to cycle activity",
                note: "When the open card has more than one page, swipe down for the next one. The dots at its edge do the same.",
                isOn: $settings.preferences.swipeToCycle
            )
            RowDivider()
            ToggleRow(
                "Swipe to dismiss activity",
                note: "Swipe up on the closed island to tuck an activity away until something new happens in it. When there is no music, swipe left to tuck everything away and right to bring it back.",
                isOn: $settings.preferences.swipeToDismiss
            )
            RowDivider()
            ToggleRow("Swipe to skip media", isOn: $settings.preferences.swipeToSkip)
        }

        SettingsCard("Tuning") {
            SliderRow(
                "Notch width",
                value: $settings.preferences.tuning.width,
                in: NotchTuning.range,
                step: 1,
                text: "\(Int(settings.preferences.tuning.width)) pt"
            )
            RowDivider()
            SliderRow(
                "Notch height",
                value: $settings.preferences.tuning.height,
                in: NotchTuning.range,
                step: 1,
                text: "\(Int(settings.preferences.tuning.height)) pt"
            )
            RowDivider()
            SliderRow(
                "Activity width on each side",
                value: $settings.preferences.maximumWing,
                in: Preferences.wingRange,
                step: 1,
                dots: 4,
                text: "\(Int(settings.preferences.maximumWing)) pt"
            )
        }
    }

    private func readLoginItem() {
        launchesAtLogin = LoginItem.isOn
        waitsForApproval = LoginItem.needsApproval
    }
}

/// A menu whose options follow the language of the app and not the one of the system.
struct OptionPicker<Option: Hashable & CaseIterable & Sendable>: View where Option.AllCases: RandomAccessCollection {
    @Environment(Localizer.self) private var localizer
    private let title: LocalizedStringResource
    @Binding private var selection: Option
    private let name: (Option) -> LocalizedStringResource

    init(_ title: LocalizedStringResource, selection: Binding<Option>, name: @escaping (Option) -> LocalizedStringResource) {
        self.title = title
        _selection = selection
        self.name = name
    }

    var body: some View {
        Picker(selection: $selection) {
            ForEach(Option.allCases, id: \.self) { option in
                Text(verbatim: localizer(name(option))).tag(option)
            }
        } label: {
            Text(verbatim: localizer(title))
        }
        .labelsHidden()
        .fixedSize()
    }
}
