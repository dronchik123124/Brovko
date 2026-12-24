import LiveNotchCore
import SwiftUI

/// Shows a text that comes with the app. Both are in English, the way their authors wrote them.
struct DocumentSheet: View {
    enum Document: String, Identifiable {
        case license = "LICENSE"
        case notices = "THIRD_PARTY_NOTICES.md"

        var id: String { rawValue }

        var title: LocalizedStringResource {
            switch self {
            case .license: "License"
            case .notices: "Work of other people"
            }
        }

        var text: String {
            Bundle.main.url(forResource: rawValue, withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        }
    }

    @Environment(\.dismiss) private var dismiss
    let document: Document

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                LText(document.title).font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { dismiss() } label: { LText("Close") }.keyboardShortcut(.defaultAction)
            }
            .padding(14)
            RowDivider()
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if document == .license {
                        code(document.text)
                    } else {
                        ForEach(Array(MarkdownBlock.read(document.text).enumerated()), id: \.offset) { show($1) }
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        }
        .frame(width: 540, height: 560)
    }

    @ViewBuilder
    private func show(_ block: MarkdownBlock) -> some View {
        switch block {
        // The title of the sheet already says it
        case .heading(let text, let level) where level > 1:
            Text(verbatim: text).font(.system(size: 14, weight: .semibold)).padding(.top, 8).accessibilityAddTraits(.isHeader)
        case .heading: EmptyView()
        case .item(let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: "\u{2022}")
                inline(text)
            }
        case .paragraph(let text): inline(text)
        case .code(let text): code(text)
        }
    }

    private func inline(_ text: String) -> some View {
        Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func code(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 10, design: .monospaced))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
