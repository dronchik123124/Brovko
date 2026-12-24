import AppKit
import SwiftUI

/// A row that leads somewhere: to a page on the web or to another window of the app.
struct LinkRow: View {
    @State private var isPointed = false
    private let title: LocalizedStringResource
    private let symbol: String
    private let isWeb: Bool
    private let open: @MainActor () -> Void

    init(_ title: LocalizedStringResource, symbol: String, to page: URL) {
        self.title = title
        self.symbol = symbol
        isWeb = true
        open = { NSWorkspace.shared.open(page) }
    }

    init(_ title: LocalizedStringResource, symbol: String, open: @escaping @MainActor () -> Void) {
        self.title = title
        self.symbol = symbol
        isWeb = false
        self.open = open
    }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
                LText(title)
                Spacer(minLength: 12)
                Image(systemName: isWeb ? "arrow.up.right" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 12)
            .frame(minHeight: 42)
            .background(.primary.opacity(isPointed ? 0.05 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isPointed = $0 }
        .accessibilityAddTraits(isWeb ? .isLink : [])
    }
}
