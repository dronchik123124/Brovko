import BrovkoCore
import SwiftUI

struct MotionPage: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(NotchDemo.self) private var notch
    @State private var lastPlayed = MotionKind.open
    @State private var preview = MotionPreview()

    var body: some View {
        if reduceMotion {
            SettingsCard {
                LText("Reduce Motion is on in System Settings, so the island uses short fades and no bounce.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
        }

        SettingsCard {
            MotionPreviewView(preview: preview)
            RowDivider()
            HStack(spacing: 8) {
                ForEach(MotionKind.allCases) { kind in
                    Button { play(kind) } label: {
                        LText(kind.title).lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity)
                    }
                }
            }
            .controlSize(.small)
            .padding(10)
        }

        SettingsCard("Preset") {
            HStack(spacing: 8) {
                ForEach(MotionPreset.allCases, id: \.self) { preset in
                    ChoiceTile(title(of: preset), isChosen: settings.preferences.motion.preset == preset) {
                        settings.preferences.motion.preset = preset
                        play(.open)
                    } picture: {
                        SpringPicture(spring: Motion(MotionSettings(preset: preset, custom: settings.preferences.motion.custom)).spring(for: .hoverIn))
                    }
                }
            }
            .padding(10)
        }

        ForEach(MotionKind.allCases) { kind in
            SettingsCard(kind.title) {
                SliderRow(
                    "Speed", value: binding(kind, \.speed), in: MotionTuning.speedRange, step: 0.05, dots: 4,
                    text: "\(tuning(kind).speed, specifier: "%.2f")x"
                ) { play(kind) }
                RowDivider()
                SliderRow(
                    "Bounce", value: binding(kind, \.bounce), in: MotionTuning.bounceRange, step: 0.01, dots: 7,
                    text: "\(Int((tuning(kind).bounce * 100).rounded()))%"
                ) { play(kind) }
            }
        }

        HStack {
            Button { notch.play(lastPlayed) } label: { LText("Play on the notch") }
            Spacer()
            Button {
                settings.preferences.motion = MotionSettings()
                play(.open)
            } label: {
                LText("Restore defaults")
            }
            .disabled(settings.preferences.motion == MotionSettings())
        }
    }

    private func title(of preset: MotionPreset) -> LocalizedStringResource {
        switch preset {
        case .calm: "Calm"
        case .standard: "Default"
        case .bouncy: "Bouncy"
        case .custom: "Custom"
        }
    }

    private func play(_ kind: MotionKind) {
        lastPlayed = kind
        preview.play(kind, motion: Motion(settings.preferences.motion, reduceMotion: reduceMotion))
    }

    private func tuning(_ kind: MotionKind) -> MotionTuning {
        settings.preferences.motion.tunings[keyPath: kind.tuning]
    }

    /// Moving a slider of a preset turns it into Custom, starting from the values on screen.
    private func binding(_ kind: MotionKind, _ field: WritableKeyPath<MotionTuning, Double>) -> Binding<Double> {
        Binding {
            tuning(kind)[keyPath: field]
        } set: { value in
            var motion = settings.preferences.motion
            motion.custom = motion.tunings
            motion.preset = .custom
            motion.custom[keyPath: kind.tuning][keyPath: field] = value
            settings.preferences.motion = motion
        }
    }
}

/// Plays a movement on the real notch. The settings window knows nothing about the island itself.
@MainActor
@Observable
final class NotchDemo {
    @ObservationIgnored let play: @MainActor (MotionKind) -> Void

    init(play: @escaping @MainActor (MotionKind) -> Void) {
        self.play = play
    }
}
