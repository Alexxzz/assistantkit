#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// Draws `Markdown` blocks with the theme's fonts and colors.
struct MarkdownRenderer {
    /// What a chat row shows, in order: runs of text, tables and rules.
    enum Segment {
        case text(NSAttributedString)
        case table(Markdown.Table)
        case rule
    }

    let theme: AssistantTheme
    var font: UIFont
    var color: UIColor

    init(theme: AssistantTheme, font: UIFont? = nil, color: UIColor? = nil) {
        self.theme = theme
        self.font = font ?? theme.fonts.body
        self.color = color ?? theme.colors.textPrimary
    }

    func segments(_ text: String) -> [Segment] {
        var segments: [Segment] = []
        var run: [Markdown.Block] = []

        func flush() {
            guard !run.isEmpty else { return }
            segments.append(.text(attributed(run)))
            run = []
        }

        for block in Markdown.blocks(text) {
            switch block {
            case let .table(table):
                flush()
                segments.append(.table(table))
            case .rule:
                flush()
                segments.append(.rule)
            default:
                run.append(block)
            }
        }
        flush()
        return segments
    }

    /// All text as one string; tables and rules are left out.
    func attributed(_ text: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for case let .text(piece) in segments(text) {
            if result.length > 0 { result.append(NSAttributedString(string: "\n")) }
            result.append(piece)
        }
        return result
    }

    private func attributed(_ blocks: [Markdown.Block]) -> NSAttributedString {
        let spacing = theme.spacing
        let result = NSMutableAttributedString()
        for (index, block) in blocks.enumerated() {
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.paragraphSpacing = spacing.s
            let piece: NSAttributedString
            switch block {
            case let .paragraph(text):
                piece = inline(text, font: font, color: color)
            case let .heading(text, level):
                piece = inline(text, font: level <= 2 ? theme.fonts.title : theme.fonts.headline, color: color)
                paragraphStyle.paragraphSpacingBefore = index == 0 ? 0 : spacing.xs
            case let .bullet(text, depth), let .numbered(_, text, depth):
                let marker: String
                if case let .numbered(number, _, _) = block { marker = "\(number)." } else { marker = depth == 0 ? "•" : "◦" }
                let line = NSMutableAttributedString(string: "\(marker)\t", attributes: [.font: font, .foregroundColor: color])
                line.append(inline(text, font: font, color: color))
                let indent = spacing.xl * CGFloat(depth + 1)
                paragraphStyle.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
                paragraphStyle.firstLineHeadIndent = indent - spacing.xl
                paragraphStyle.headIndent = indent
                paragraphStyle.paragraphSpacing = spacing.xs
                piece = line
            case let .quote(text):
                piece = inline(text, font: font, color: theme.colors.textSecondary)
                paragraphStyle.firstLineHeadIndent = spacing.m
                paragraphStyle.headIndent = spacing.m
            case let .code(text):
                piece = NSAttributedString(string: text, attributes: [.font: theme.fonts.code, .foregroundColor: theme.colors.textSecondary,
                                                                      .backgroundColor: theme.colors.codeBackground])
            case .table, .rule:
                continue
            }
            let styled = NSMutableAttributedString(attributedString: piece)
            // Line breaks inside a block stay in the same paragraph, so they get no paragraph spacing.
            styled.mutableString.replaceOccurrences(of: "\n", with: "\u{2028}", range: NSRange(location: 0, length: styled.length))
            if index < blocks.count - 1 { styled.append(NSAttributedString(string: "\n")) }
            styled.addAttribute(.paragraphStyle, value: paragraphStyle, range: NSRange(location: 0, length: styled.length))
            result.append(styled)
        }
        return result
    }

    /// Inline Markdown (bold, italic, strikethrough, code, links).
    func inline(_ text: String, font: UIFont, color: UIColor) -> NSAttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace,
                                                              failurePolicy: .returnPartiallyParsedIfPossible)
        guard let parsed = try? AttributedString(markdown: text, options: options) else {
            return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        }
        let output = NSMutableAttributedString()
        for run in parsed.runs {
            let piece = String(parsed[run.range].characters)
            var runFont = font
            var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: color]
            if let intent = run.inlinePresentationIntent {
                var traits: UIFontDescriptor.SymbolicTraits = []
                if intent.contains(.stronglyEmphasized) { traits.insert(.traitBold) }
                if intent.contains(.emphasized) { traits.insert(.traitItalic) }
                if intent.contains(.code) {
                    runFont = theme.fonts.code
                    attributes[.backgroundColor] = theme.colors.codeBackground
                } else if !traits.isEmpty, let descriptor = font.fontDescriptor.withSymbolicTraits(traits) {
                    runFont = UIFont(descriptor: descriptor, size: 0)
                }
                if intent.contains(.strikethrough) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            }
            if let link = run.link { attributes[.link] = link }
            attributes[.font] = runFont
            output.append(NSAttributedString(string: piece, attributes: attributes))
        }
        return output
    }
}

extension Markdown.Alignment {
    var textAlignment: NSTextAlignment {
        switch self {
        case .natural: return .natural
        case .center: return .center
        case .right: return .right
        }
    }
}
#endif
