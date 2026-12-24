import LiveNotchCore
import SwiftUI

struct DisplayPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        IndicatorCards(
            "Brightness indicator", note: "When the brightness changes, a thin bar beside the camera shows how much of it there is.",
            replacing: "Live Notch takes the brightness keys, changes the brightness itself and shows only its own indicator. Without this both indicators appear. Works for the built-in display, all others stay with macOS.",
            kind: settings.preferences.brightness.isOn ? .brightness : .keyboardLight,
            lendsLook: settings.preferences.keyboardLight, settings: $settings.preferences.brightness
        )

        SettingsCard {
            ToggleRow(
                "Keyboard light indicator",
                note: "Appears next to the one from macOS. Stays away while macOS adjusts the keyboard light by itself, because then it would come up all day long. Looks like the brightness indicator.",
                demo: .keyboardLight, isOn: $settings.preferences.keyboardLight
            )
        }
    }
}
