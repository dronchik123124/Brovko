import SwiftUI

/// One option among a few, shown as a small picture with a ring around the chosen one.
struct ChoiceTile<Picture: View>: View {
    private let title: LocalizedStringResource
    private let isChosen: Bool
    private let choose: () -> Void
    private let picture: Picture

    init(_ title: LocalizedStringResource, isChosen: Bool, choose: @escaping () -> Void, @ViewBuilder picture: () -> Picture) {
        self.title = title
        self.isChosen = isChosen
        self.choose = choose
        self.picture = picture()
    }

    var body: some View {
        Button(action: choose) {
            VStack(spacing: 6) {
                picture
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.primary.opacity(0.06), in: shape)
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(.primary.opacity(0.12)) }
                    .padding(3.5)
                    .overlay {
                        RoundedRectangle(cornerRadius: 12.5, style: .continuous)
                            .strokeBorder(.tint, lineWidth: 2.5)
                            .opacity(isChosen ? 1 : 0)
                    }
                LText(title)
                    .font(.system(size: 12, weight: isChosen ? .semibold : .regular))
                    .foregroundStyle(isChosen ? .primary : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 9, style: .continuous) }
}
