import LiveNotchCore
import SwiftUI

/// Everything that can be set for one indicator. The volume and the brightness differ only in a few words.
struct IndicatorCards: View {
    @Environment(NotchDemo.self) private var notch
    @Environment(AppSettings.self) private var app
    private let title: LocalizedStringResource
    private let note: LocalizedStringResource
    private let replacing: LocalizedStringResource
    private let kind: HUD.Kind
    private let lendsLook: Bool
    @Binding private var settings: IndicatorSettings

    /// - Parameter replacing: explains what happens with the keys when the system indicator is replaced.
    /// - Parameter lendsLook: another indicator that is on looks the same, so the look matters even when this one is off.
    init(
        _ title: LocalizedStringResource, note: LocalizedStringResource, replacing: LocalizedStringResource, kind: HUD.Kind, lendsLook: Bool = false,
        settings: Binding<IndicatorSettings>
    ) {
        self.title = title
        self.note = note
        self.replacing = replacing
        self.kind = kind
        self.lendsLook = lendsLook
        _settings = settings
    }

    private var isVolume: Bool { kind == .volume }

    var body: some View {
        @Bindable var app = app

        SettingsCard {
            ToggleRow(title, note: note, demo: isVolume ? .volume : .brightness, isOn: $settings.isOn)
            if settings.isOn {
                RowDivider()
                ToggleRow("Replace the system indicator", note: replacing, demo: isVolume ? .volumeKeys : .brightnessKeys, isOn: $settings.replacesSystem)
                if settings.replacesSystem {
                    KeyAccessRow()
                    RowDivider()
                    ToggleRow(
                        "Push at the limit",
                        note: "When there is nowhere left to go, another press stretches the island a little. One switch for volume and brightness.",
                        demo: .limit, isOn: $app.preferences.pushesAtTheLimit
                    )
                }
            }
        }

        if settings.isOn || lendsLook {
            SettingsCard {
                SliderRow(
                    "Duration", value: $settings.duration, in: IndicatorSettings.durationRange, step: 0.1, dots: 10,
                    text: "\(settings.duration, specifier: "%.1f") s"
                )
                RowDivider()
                ToggleRow(
                    "Show percentage", note: "Puts the exact number next to the bar.",
                    demo: isVolume ? .volumePercent : .brightnessPercent, isOn: $settings.showsPercent
                )
            }
            .onChange(of: settings.showsPercent, demonstrate)

            SettingsCard("Bar style") { BarStylePicker(settings: $settings) }
                .onChange(of: settings.look, demonstrate)
        }
    }

    private func demonstrate() {
        notch.show(HUD(kind: kind, level: 0.62), settings.duration)
    }
}

/// Tells what is missing before the keys can be taken, or nothing at all when everything works.
private struct KeyAccessRow: View {
    @Environment(MediaKeys.self) private var keys

    var body: some View {
        if let text {
            RowDivider()
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: isTrouble ? "exclamationmark.triangle.fill" : "info.circle")
                    .foregroundStyle(isTrouble ? AnyShapeStyle(.orange) : AnyShapeStyle(.tertiary))
                LText(text)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if keys.access != .granted {
                    Button(action: keys.grant) { LText("Grant") }
                } else if keys.isFailed {
                    Button(action: keys.retry) { LText("Try again") }
                }
            }
            .padding(12)
        }
    }

    private var isTrouble: Bool { keys.access != .granted || keys.isFailed }

    private var text: LocalizedStringResource? {
        switch keys.access {
        case .granted where keys.isFailed:
            "macOS did not let Live Notch take the keys, so they work as usual and both indicators appear."
        case .granted:
            if #available(macOS 27.3, *) { "While Live Notch takes the keys, macOS shows its own mark in the menu bar." } else { nil }
        case .partial:
            "Live Notch may control other apps, but not take the keys. In System Settings choose Override System Protections for it, Choose Apps is not enough."
        case .missing:
            if #available(macOS 27.3, *) {
                "Live Notch needs your permission to take the keys, until then both indicators appear. In System Settings add it to System & App Protection Override and choose Override System Protections, Choose Apps is not enough. After that macOS shows its own mark in the menu bar."
            } else if #available(macOS 27, *) {
                "Live Notch needs your permission to take the keys, until then both indicators appear. In System Settings turn it on under Privacy & Security, Device Control and Data Access."
            } else {
                "Live Notch needs your permission to take the keys, until then both indicators appear. In System Settings turn it on under Privacy & Security, Accessibility."
            }
        }
    }
}
