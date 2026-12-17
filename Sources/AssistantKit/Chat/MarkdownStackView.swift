#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A read-only text view for Markdown: selectable, with links that go to the chat's action handler.
final class MarkdownTextView: UITextView, UITextViewDelegate {
    private let onLink: (URL) -> Void

    init(theme: AssistantTheme, onLink: @escaping (URL) -> Void) {
        self.onLink = onLink
        super.init(frame: .zero, textContainer: nil)
        isEditable = false
        isScrollEnabled = false
        backgroundColor = .clear
        textContainerInset = .zero
        textContainer.lineFragmentPadding = 0
        adjustsFontForContentSizeCategory = true
        linkTextAttributes = [.foregroundColor: theme.colors.accent, .underlineStyle: NSUnderlineStyle.single.rawValue]
        dataDetectorTypes = []
        delegate = self
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
        guard case let .link(url) = textItem.content else { return defaultAction }
        return UIAction { [onLink] _ in onLink(url) }
    }
}

/// Markdown segments stacked: text views, tables and rules. While an answer streams in, the views that are
/// already there are updated in place, so the row does not flicker.
final class MarkdownStackView: UIStackView {
    private var shown: [Shown] = []
    private let theme: AssistantTheme
    private let onLink: (URL) -> Void

    private enum Shown: Equatable {
        case text
        case table(Markdown.Table)
        case rule
    }

    init(theme: AssistantTheme, onLink: @escaping (URL) -> Void) {
        self.theme = theme
        self.onLink = onLink
        super.init(frame: .zero)
        axis = .vertical
        spacing = theme.spacing.s
    }

    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(_ segments: [MarkdownRenderer.Segment]) {
        for (index, segment) in segments.enumerated() {
            let wanted: Shown
            switch segment {
            case .text: wanted = .text
            case let .table(table): wanted = .table(table)
            case .rule: wanted = .rule
            }
            if index < shown.count, shown[index] == wanted {
                if case let .text(text) = segment { (arrangedSubviews[index] as? UITextView)?.attributedText = text }
                continue
            }
            let view: UIView
            switch segment {
            case let .text(text):
                let textView = MarkdownTextView(theme: theme, onLink: onLink)
                textView.attributedText = text
                view = textView
            case let .table(table):
                view = makeTable(table)
            case .rule:
                view = HairlineView(color: theme.colors.separator)
            }
            if index < shown.count {
                let old = arrangedSubviews[index]
                removeArrangedSubview(old)
                old.removeFromSuperview()
                insertArrangedSubview(view, at: index)
                shown[index] = wanted
            } else {
                addArrangedSubview(view)
                shown.append(wanted)
            }
        }
        while shown.count > segments.count {
            let old = arrangedSubviews[shown.count - 1]
            removeArrangedSubview(old)
            old.removeFromSuperview()
            shown.removeLast()
        }
    }

    private func makeTable(_ table: Markdown.Table) -> UIView {
        let renderer = MarkdownRenderer(theme: theme)
        let header = table.header.map { renderer.inline($0, font: theme.fonts.calloutBold, color: theme.colors.textPrimary) }
        let rows = table.rows.map { row in row.map { renderer.inline($0, font: theme.fonts.callout, color: theme.colors.textPrimary) } }
        let grid = TableGridView(theme: theme, header: header, rows: rows, alignments: table.alignments.map(\.textAlignment), bordered: true)
        grid.accessibilityLabel = ([table.header] + table.rows).map { $0.joined(separator: ", ") }.joined(separator: ". ")
        grid.isAccessibilityElement = true
        return grid
    }
}
#endif
