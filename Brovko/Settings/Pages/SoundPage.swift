import BrovkoCore
import SwiftUI

struct SoundPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        IndicatorCards(
            "Volume indicator",
            replacing: "Brovko takes the volume keys, changes the volume itself and shows only its own indicator. Without this both indicators appear. Devices without a volume of their own, such as many displays, stay with macOS.",
            kind: .volume, settings: $settings.preferences.volume
        ) {
            RowDivider()
            ToggleRow(
                "Push at the limit",
                note: "When there is nowhere left to go, another press stretches the island a little. The same happens with brightness.",
                isOn: $settings.preferences.pushesAtTheLimit
            )
        }
    }
}
