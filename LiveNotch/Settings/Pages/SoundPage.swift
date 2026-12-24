import LiveNotchCore
import SwiftUI

struct SoundPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        IndicatorCards(
            "Volume indicator", note: "When the volume changes, a thin bar beside the camera shows how loud it is.",
            replacing: "Live Notch takes the volume keys, changes the volume itself and shows only its own indicator. Without this both indicators appear. Devices without a volume of their own, such as many displays, stay with macOS. So does the mute key while an app uses the microphone, because it may mute the microphone.",
            kind: .volume, settings: $settings.preferences.volume
        )
    }
}
