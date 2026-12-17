#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A proposed change: header with icon and status, summary, bullet details or rows before → after, a risk
/// warning, and Reject / Approve while pending. A high-risk change with a confirmation phrase asks the user to
/// type it before Approve is sent. Rows past `BlockState.rowLimit` hide behind "Show all".
final class ApprovalCardView: BorderedView {
    private let block: ApprovalBlock
    private let context: BlockContext

    init(block: ApprovalBlock, context: BlockContext) {
        self.block = block
        self.context = context
        super.init(frame: .zero)
        let theme = context.theme
        backgroundColor = theme.colors.surface
        roundCorners(theme.radius.card)
        borderColor = theme.colors.cardBorder ?? theme.colors.separator

        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.m)
        stack.addArrangedSubview(makeHeader())
        var content: [UIView] = []
        if let summary = block.summary, !summary.isEmpty {
            let label = UILabel(font: theme.fonts.body, color: theme.colors.textPrimary, lines: 0)
            label.attributedText = MarkdownRenderer(theme: theme).attributed(summary)
            content.append(label)
        }
        if let details = block.details, !details.isEmpty {
            let label = UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, lines: 0)
            label.attributedText = MarkdownRenderer(theme: theme, font: theme.fonts.callout, color: theme.colors.textSecondary)
                .attributed(details.map { "- \($0)" }.joined(separator: "\n"))
            content.append(label)
        }
        content += makeGroups()
        content.forEach(stack.addArrangedSubview)
        if block.status == .rejected { content.forEach { $0.alpha = 0.5 } }

        if block.risk == .high, block.status == .pending {
            stack.addArrangedSubview(warning())
        }
        switch block.status {
        case .pending:
            let reject = AssistantButton(title: block.rejectTitle ?? theme.strings.reject, style: .secondary, theme: theme) { [weak self] in
                self?.decide(false)
            }
            let approve = AssistantButton(title: block.approveTitle ?? theme.strings.approve, style: .primary, theme: theme) { [weak self] in
                self?.decide(true)
            }
            approve.setLoading(context.state.isBusy)
            approve.isEnabled = context.state.isEnabled
            reject.isEnabled = context.state.isEnabled && !context.state.isBusy
            stack.addArrangedSubview(UIStackView(axis: .horizontal, spacing: theme.spacing.s, distribution: .fillEqually,
                                                 arrangedSubviews: [reject, approve]))
        case .applied, .rejected, .failed:
            if let text = block.statusText, !text.isEmpty {
                stack.addArrangedSubview(HairlineView(color: theme.colors.separator))
                let (icon, color) = statusLook
                let image = UIImageView(image: theme.icons.image(icon, font: theme.fonts.callout))
                image.tintColor = color
                image.hugHorizontally()
                let label = UILabel(font: theme.fonts.callout, color: block.status == .failed ? color : theme.colors.textSecondary,
                                    lines: 0, text: text)
                stack.addArrangedSubview(UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .firstBaseline,
                                                     arrangedSubviews: [image, label]))
            }
        }
        addSubview(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(all: theme.spacing.cardPadding))
        accessibilityElements = nil
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private var statusTitle: String {
        let strings = context.theme.strings
        switch block.status {
        case .pending: return strings.statusPending
        case .applied: return strings.statusApplied
        case .rejected: return strings.statusRejected
        case .failed: return strings.statusFailed
        }
    }

    private var statusLook: (icon: String, color: UIColor) {
        let theme = context.theme
        switch block.status {
        case .pending: return (theme.icons.approval, theme.colors.warning)
        case .applied: return (theme.icons.checkFilled, theme.colors.success)
        case .rejected: return (theme.icons.rejected, theme.colors.textSecondary)
        case .failed: return (theme.icons.failed, theme.colors.destructive)
        }
    }

    private func makeHeader() -> UIView {
        let theme = context.theme
        let header = BlockCardView.header(theme: theme, title: block.title, subtitle: block.subtitle,
                                          icon: block.icon ?? theme.icons.approval, iconColor: theme.colors.accent)
        guard theme.layout.showsStatusBadge else { return header }
        let badge = StatusBadge(text: statusTitle, color: statusLook.color, theme: theme)
        let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .top, arrangedSubviews: [header, badge])
        return row
    }

    private func makeGroups() -> [UIView] {
        let theme = context.theme
        guard let groups = block.groups, !groups.isEmpty else { return [] }
        let limit = context.state.rowLimit ?? .max
        var shown = 0
        var views: [UIView] = []
        for group in groups where shown < limit {
            let rows = UIStackView(axis: .vertical, spacing: 0)
            if let title = group.title, !title.isEmpty {
                let label = UILabel(font: theme.fonts.captionBold, color: theme.colors.textSecondary, lines: 0, text: title.uppercased())
                rows.addArrangedSubview(label)
                rows.setCustomSpacing(theme.spacing.xs, after: label)
            }
            for row in group.rows.prefix(limit - shown) {
                if rows.arrangedSubviews.contains(where: { $0 is ChangeRowView }) {
                    rows.addArrangedSubview(HairlineView(color: theme.colors.separator))
                }
                rows.addArrangedSubview(ChangeRowView(row, theme: theme))
                shown += 1
            }
            views.append(rows)
        }
        if shown < block.rowCount {
            views.append(AssistantButton(title: theme.strings.showAll(block.rowCount), style: .plain, theme: theme) { [context] in
                context.send(.showAll(itemId: context.itemId))
            })
        }
        return views
    }

    private func warning() -> UIView {
        let theme = context.theme
        let icon = UIImageView(image: theme.icons.image(theme.icons.warning, font: theme.fonts.caption))
        icon.tintColor = theme.colors.warning
        icon.hugHorizontally()
        let label = UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, lines: 0, text: theme.strings.highRisk)
        let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .firstBaseline, arrangedSubviews: [icon, label])
        let box = UIView()
        box.backgroundColor = theme.colors.warning.withAlphaComponent(0.1)
        box.roundCorners(theme.radius.small)
        box.addSubview(row)
        row.pinEdges(to: box, insets: UIEdgeInsets(all: theme.spacing.s))
        return box
    }

    private func decide(_ approve: Bool) {
        guard approve, let phrase = block.confirmationPhrase, !phrase.isEmpty else {
            context.send(.decide(itemId: context.itemId, approve: approve, confirmation: nil))
            return
        }
        let strings = context.theme.strings
        let alert = UIAlertController(title: strings.confirmTitle,
                                      message: [block.summary, String(format: strings.confirmMessage, phrase)].compactMap { $0 }.joined(separator: "\n\n"),
                                      preferredStyle: .alert)
        alert.addTextField { $0.placeholder = phrase }
        let confirm = UIAlertAction(title: block.approveTitle ?? strings.approve, style: .destructive) { [context, weak alert] _ in
            context.send(.decide(itemId: context.itemId, approve: true, confirmation: alert?.textFields?.first?.text))
        }
        confirm.isEnabled = false
        alert.addAction(UIAlertAction(title: strings.cancel, style: .cancel))
        alert.addAction(confirm)
        if let field = alert.textFields?.first {
            field.addAction(UIAction { [weak field] _ in confirm.isEnabled = field?.text == phrase }, for: .editingChanged)
        }
        context.presenter?.present(alert, animated: true)
    }
}

/// A small capsule with a status, for example "Waiting for you".
final class StatusBadge: UIView {
    init(text: String, color: UIColor, theme: AssistantTheme) {
        super.init(frame: .zero)
        backgroundColor = color.withAlphaComponent(0.14)
        let label = UILabel(font: theme.fonts.captionBold, color: color, text: text)
        addSubview(label)
        label.pinEdges(to: self, insets: UIEdgeInsets(top: 3, left: theme.spacing.s, bottom: 3, right: theme.spacing.s))
        hugHorizontally()
        label.hugHorizontally()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
    }
}

/// One row of a change: a mark (•, + or −), the name, and "before → after". Added rows are green, removed rows
/// struck through.
final class ChangeRowView: UIView {
    init(_ row: ApprovalBlock.Row, theme: AssistantTheme) {
        super.init(frame: .zero)
        let mark = UILabel(font: theme.fonts.bodyBold, color: theme.colors.textTertiary)
        mark.hugHorizontally()
        mark.textAlignment = .center
        let title = UILabel(font: theme.fonts.body, color: theme.colors.textPrimary, lines: 0, text: row.title)
        let detail = UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, lines: 0)

        switch row.kind {
        case .changed, .info:
            mark.text = "•"
            let text = NSMutableAttributedString()
            if let before = row.before { text.append(NSAttributedString(string: before + (row.after == nil ? "" : "  →  "))) }
            if let after = row.after {
                text.append(NSAttributedString(string: after, attributes: [.font: theme.fonts.calloutBold, .foregroundColor: theme.colors.textPrimary]))
            }
            detail.attributedText = text
            accessibilityLabel = [row.title, row.before.map { "from \($0)" }, row.after.map { "to \($0)" }].compactMap { $0 }.joined(separator: ", ")
        case .added:
            mark.text = "+"
            mark.textColor = theme.colors.success
            title.textColor = theme.colors.success
            detail.text = row.after
            backgroundColor = theme.colors.addedRow
            roundCorners(theme.radius.small)
            accessibilityLabel = "Added: \(row.title), \(row.after ?? "")"
        case .removed:
            mark.text = "−"
            mark.textColor = theme.colors.destructive
            let struck: [NSAttributedString.Key: Any] = [.strikethroughStyle: NSUnderlineStyle.single.rawValue]
            title.attributedText = NSAttributedString(string: row.title, attributes: struck)
            title.textColor = theme.colors.textSecondary
            detail.attributedText = NSAttributedString(string: row.before ?? "", attributes: struck)
            accessibilityLabel = "Removed: \(row.title), \(row.before ?? "")"
        }
        isAccessibilityElement = true
        detail.isHidden = (detail.attributedText?.length ?? 0) == 0

        let texts = UIStackView(axis: .vertical, spacing: theme.spacing.xxs, arrangedSubviews: [title, detail])
        let line = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .firstBaseline, arrangedSubviews: [mark, texts])
        mark.widthAnchor.constraint(equalToConstant: theme.spacing.m).isActive = true
        addSubview(line)
        line.pinEdges(to: self, insets: UIEdgeInsets(top: theme.spacing.s, left: theme.spacing.xs, bottom: theme.spacing.s, right: theme.spacing.xs))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
#endif
