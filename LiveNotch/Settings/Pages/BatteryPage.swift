import LiveNotchCore
import SwiftUI

struct BatteryPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow(
                "Battery notices", note: "The island tells for a moment when something happens to the battery of this Mac.",
                isOn: $settings.preferences.battery.isOn
            )
            if PowerSources.battery == nil {
                RowDivider()
                StatusRow(text: "This Mac has no battery.")
            }
        }
        if settings.preferences.battery.isOn {
            events($settings.preferences.battery)
            NoticeLook(kind: .battery, duration: $settings.preferences.battery.duration, range: BatterySettings.durationRange)
        }
    }

    private func events(_ battery: Binding<BatterySettings>) -> some View {
        SettingsCard("What to tell") {
            ToggleRow("Power connected or disconnected", isOn: battery.tellsPower)
            RowDivider()
            ToggleRow("Fully charged", isOn: battery.tellsCharged)
            RowDivider()
            ToggleRow("Low Power Mode", isOn: battery.tellsLowPower)
            RowDivider()
            ToggleRow(
                "Low battery",
                note: "Live Notch warns at this level and once more at 5%. macOS has its own warning at 10%, and no app can turn it off.",
                isOn: battery.tellsLow
            )
            if battery.wrappedValue.tellsLow {
                WarningRows(level: battery.lowLevel, range: BatterySettings.lowRange, dots: 9, hasSound: battery.soundsLow)
            }
        }
    }
}

struct ConnectivityPage: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings

        SettingsCard {
            ToggleRow(
                "Device notices",
                note: "The island tells for a moment about headphones and about everything that connects over Bluetooth: speakers, keyboards, mice, trackpads and game controllers.",
                isOn: $settings.preferences.devices.isOn
            )
        }
        if settings.preferences.devices.isOn {
            events($settings.preferences.devices)
            NoticeLook(kind: .device, duration: $settings.preferences.devices.duration, range: DeviceSettings.durationRange) {
                DeviceStylePicker(style: $settings.preferences.devices.style)
                RowDivider()
            }
        }
    }

    private func events(_ devices: Binding<DeviceSettings>) -> some View {
        SettingsCard("What to tell") {
            ToggleRow("Connected", isOn: devices.tellsConnected)
            RowDivider()
            ToggleRow("Disconnected", isOn: devices.tellsDisconnected)
            RowDivider()
            ToggleRow("Low battery", isOn: devices.tellsLow)
            if devices.wrappedValue.tellsLow {
                WarningRows(level: devices.lowLevel, range: DeviceSettings.lowRange, dots: 10, hasSound: devices.soundsLow)
            }
            RowDivider()
            StatusRow(text: "The charge appears only when macOS knows it. For AirPods macOS may show its own notice too, and no app can turn it off.")
        }
    }
}

private struct WarningRows: View {
    @Binding var level: Double
    let range: ClosedRange<Double>
    let dots: Int
    @Binding var hasSound: Bool

    var body: some View {
        RowDivider()
        SliderRow("Warn at", value: $level, in: range, step: 5, dots: dots, text: "\(Int(level))%")
        RowDivider()
        ToggleRow("Sound with the warning", isOn: Binding(
            get: { hasSound },
            set: { isOn in
                hasSound = isOn
                if isOn { NoticeSound.play() }
            }
        ))
    }
}
