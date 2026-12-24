import LiveNotchCore
import SwiftUI

/// A titled group of rows with thin lines between them.
struct SettingsCard<Content: View>: View {
    private let title: LocalizedStringResource?
    private let content: Content

    init(_ title: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                LText(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 8)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) { content }
                .background(.primary.opacity(0.045))
                .clipShape(shape)
                .overlay { shape.strokeBorder(.primary.opacity(0.08)) }
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }
}

struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.08))
            .frame(height: 1)
    }
}

/// A label on the left and any control on the right.
struct SettingsRow<Control: View>: View {
    private let title: LocalizedStringResource
    private let note: LocalizedStringResource?
    private let demo: Demo?
    private let control: Control

    init(_ title: LocalizedStringResource, note: LocalizedStringResource? = nil, demo: Demo? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.note = note
        self.demo = demo
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 6) {
            LText(title)
                .fixedSize(horizontal: false, vertical: true)
            if let note { InfoButton(title, note: note, demo: demo) }
            Spacer(minLength: 12)
            control
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .frame(minHeight: 42)
    }
}

struct ToggleRow: View {
    @Environment(Localizer.self) private var localizer
    private let title: LocalizedStringResource
    private let note: LocalizedStringResource?
    private let demo: Demo?
    @Binding private var isOn: Bool

    init(_ title: LocalizedStringResource, note: LocalizedStringResource? = nil, demo: Demo? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.note = note
        self.demo = demo
        _isOn = isOn
    }

    var body: some View {
        SettingsRow(title, note: note, demo: demo) {
            Toggle(isOn: $isOn) { Text(verbatim: localizer(title)) }
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}
