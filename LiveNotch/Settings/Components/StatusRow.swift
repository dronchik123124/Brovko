import SwiftUI

/// A sentence about how things stand, with a button when something can be done about it.
struct StatusRow<Control: View>: View {
    let text: LocalizedStringResource
    let symbol: String
    let isTrouble: Bool
    let control: Control

    init(text: LocalizedStringResource, symbol: String = "info.circle", isTrouble: Bool = false, @ViewBuilder control: () -> Control = { EmptyView() }) {
        self.text = text
        self.symbol = symbol
        self.isTrouble = isTrouble
        self.control = control()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: isTrouble ? "exclamationmark.triangle.fill" : symbol)
                .foregroundStyle(isTrouble ? AnyShapeStyle(.orange) : AnyShapeStyle(.tertiary))
            LText(text)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            control
        }
        .padding(12)
    }
}
