import BrovkoCore
import SwiftUI

struct DisplayPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        IndicatorCards(
            "Brightness indicator",
            replacing: "Brovko takes the brightness keys, changes the brightness itself and shows only its own indicator. Without this both indicators appear. Works for the built-in display, all others stay with macOS.",
            kind: .brightness, settings: $settings.preferences.brightness
        ) { EmptyView() }

        SettingsCard {
            ToggleRow(
                "Keyboard light indicator",
                note: "Appears next to the one from macOS. Stays away while macOS adjusts the keyboard light by itself, because then it would come up all day long.",
                isOn: $settings.preferences.keyboardLight
            )
        }
    }
}
