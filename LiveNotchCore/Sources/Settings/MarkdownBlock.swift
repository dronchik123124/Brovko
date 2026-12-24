import Foundation

/// The little of Markdown that our own notices use.
public enum MarkdownBlock: Equatable, Sendable {
    case heading(String, level: Int)
    case paragraph(String)
    case item(String)
    case code(String)

    public static func read(_ text: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var code: [String]?

        func endParagraph() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            paragraph = []
        }

        for line in text.components(separatedBy: .newlines) {
            if line.hasPrefix("```") {
                endParagraph()
                if let lines = code { blocks.append(.code(lines.joined(separator: "\n"))) }
                code = code == nil ? [] : nil
            } else if code != nil {
                code?.append(line)
            } else if line.hasPrefix("#") {
                endParagraph()
                let level = line.prefix { $0 == "#" }.count
                blocks.append(.heading(line.dropFirst(level).trimmingCharacters(in: .whitespaces), level: level))
            } else if line.hasPrefix("- ") {
                endParagraph()
                blocks.append(.item(String(line.dropFirst(2))))
            } else if line.isEmpty {
                endParagraph()
            } else {
                paragraph.append(line)
            }
        }
        endParagraph()
        if let code { blocks.append(.code(code.joined(separator: "\n"))) }
        return blocks
    }
}
