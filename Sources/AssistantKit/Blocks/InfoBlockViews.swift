#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// KPI tiles in a two-column grid: label, a large value, and the change with an arrow in green or red.
final class KPIGridView: UIView {
    init(block: KPIBlock, context: BlockContext) {
        super.init(frame: .zero)
        let theme = context.theme
        let columns = block.tiles.count == 1 ? 1 : 2
        let grid = UIStackView(axis: .vertical, spacing: theme.spacing.s)
        stride(from: 0, to: block.tiles.count, by: columns).forEach { start in
            let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, distribution: .fillEqually)
            for tile in block.tiles[start..<min(start + columns, block.tiles.count)] {
                row.addArrangedSubview(Self.tile(tile, context: context))
            }
            if row.arrangedSubviews.count < columns { row.addArrangedSubview(UIView()) }
            grid.addArrangedSubview(row)
        }
        addSubview(grid)
        grid.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private static func tile(_ tile: KPIBlock.Tile, context: BlockContext) -> UIView {
        let theme = context.theme
        let hidden = context.hidesPrivateValues && tile.isPrivate == true
        let label = UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, lines: 2, text: tile.label)
        let value = UILabel(font: theme.fonts.kpiValue, color: theme.colors.textPrimary, text: context.format(tile.value, isPrivate: tile.isPrivate))
        value.adjustsFontSizeToFitWidth = true
        value.minimumScaleFactor = 0.6
        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.xxs, arrangedSubviews: [label, value])
        var accessibility = "\(tile.label), \(value.text ?? "")"
        if let delta = tile.delta, !hidden {
            let color = tile.isGood.map { $0 ? theme.colors.success : theme.colors.destructive } ?? theme.colors.textSecondary
            let line = NSMutableAttributedString()
            if delta.sign != 0, let image = theme.icons.image(delta.sign > 0 ? theme.icons.deltaUp : theme.icons.deltaDown,
                                                              font: theme.fonts.captionBold)?.withTintColor(color) {
                line.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
                line.append(NSAttributedString(string: " "))
            }
            line.append(NSAttributedString(string: theme.formatter.signed(delta), attributes: [.font: theme.fonts.captionBold, .foregroundColor: color]))
            if let caption = tile.caption {
                line.append(NSAttributedString(string: " " + caption, attributes: [.font: theme.fonts.caption,
                                                                                   .foregroundColor: theme.colors.textSecondary]))
            }
            let deltaLabel = UILabel(font: theme.fonts.caption, color: color, lines: 2)
            deltaLabel.attributedText = line
            stack.addArrangedSubview(deltaLabel)
            accessibility += ", \(theme.formatter.signed(delta)) \(tile.caption ?? "")"
        }
        let container = UIView()
        container.backgroundColor = theme.colors.surfaceSecondary
        container.roundCorners(theme.radius.medium)
        container.addSubview(stack)
        stack.pinEdges(to: container, insets: UIEdgeInsets(all: theme.spacing.m))
        container.isAccessibilityElement = true
        container.accessibilityLabel = accessibility
        return container
    }
}

/// A table with aligned columns, a shaded header and a line between rows. Long cells wrap; it scrolls sideways
/// when the columns do not fit.
final class TableGridView: UIView {
    convenience init(block: TableBlock, context: BlockContext) {
        let theme = context.theme
        let numeric = block.columns.map { column in
            column.kind.map { [.number, .money, .percent].contains($0) } ?? block.rows.contains { $0[column.key]?.isNumeric == true }
        }
        let header = block.columns.map {
            NSAttributedString(string: $0.label, attributes: [.font: theme.fonts.captionBold, .foregroundColor: theme.colors.textSecondary])
        }
        let rows = block.rows.map { row in
            zip(block.columns, numeric).map { column, isNumeric in
                NSAttributedString(string: row[column.key].map { context.format($0, isPrivate: column.isPrivate) } ?? "",
                                   attributes: [.font: isNumeric ? theme.fonts.digits : theme.fonts.callout,
                                                .foregroundColor: theme.colors.textPrimary])
            }
        }
        self.init(theme: theme, header: header, rows: rows, alignments: numeric.map { $0 ? .right : .natural }, bordered: false)
        accessibilityLabel = ([block.columns.map(\.label)] + rows.map { $0.map(\.string) }).map { $0.joined(separator: ", ") }
            .joined(separator: ". ")
        isAccessibilityElement = true
    }

    init(theme: AssistantTheme, header: [NSAttributedString], rows: [[NSAttributedString]], alignments: [NSTextAlignment], bordered: Bool) {
        super.init(frame: .zero)
        let all = [header] + rows
        let widths = header.indices.map { column in
            let widest = all.map { row in
                column < row.count ? row[column].boundingRect(with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
                                                              options: [.usesLineFragmentOrigin], context: nil).width : 0
            }.max() ?? 0
            return min(max(ceil(widest), 24), theme.sizes.maxColumnWidth)
        }

        let grid = UIStackView(axis: .vertical, spacing: 0)
        for (index, cells) in all.enumerated() {
            let line = UIStackView(axis: .horizontal, spacing: theme.spacing.m, alignment: .top)
            for (column, width) in widths.enumerated() {
                let label = UILabel(font: theme.fonts.callout, color: theme.colors.textPrimary, lines: 0)
                label.attributedText = column < cells.count ? cells[column] : nil
                label.textAlignment = column < alignments.count ? alignments[column] : .natural
                label.widthAnchor.constraint(equalToConstant: width).isActive = true
                line.addArrangedSubview(label)
            }
            let row = UIView()
            row.backgroundColor = index == 0 ? theme.colors.surfaceSecondary : .clear
            row.addSubview(line)
            let vertical = index == 0 ? theme.spacing.s : theme.spacing.xs + 3
            line.pinEdges(to: row, insets: UIEdgeInsets(top: vertical, left: theme.spacing.s, bottom: vertical, right: theme.spacing.s))
            if index < all.count - 1 {
                let separator = HairlineView(color: theme.colors.separator)
                row.addSubview(separator)
                separator.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([
                    separator.leadingAnchor.constraint(equalTo: row.leadingAnchor),
                    separator.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                    separator.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                ])
            }
            grid.addArrangedSubview(row)
        }

        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = true
        scroll.alwaysBounceHorizontal = false
        addSubview(scroll)
        scroll.pinEdges(to: self)
        scroll.addSubview(grid)
        grid.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            grid.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            grid.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
            grid.widthAnchor.constraint(greaterThanOrEqualTo: scroll.frameLayoutGuide.widthAnchor),
        ])
        roundCorners(theme.radius.medium)
        clipsToBounds = true
        if bordered {
            let border = BorderedView()
            border.isUserInteractionEnabled = false
            border.borderColor = theme.colors.separator
            border.roundCorners(theme.radius.medium)
            addSubview(border)
            border.pinEdges(to: self)
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// A tinted note with an icon: a tip, a success, a warning or an error.
final class NoticeView: UIView {
    init(block: NoticeBlock, context: BlockContext) {
        super.init(frame: .zero)
        let theme = context.theme
        let tint = theme.colors.tone(block.tone)
        backgroundColor = tint.withAlphaComponent(0.12)
        roundCorners(theme.radius.card)

        let icon = UIImageView(image: theme.icons.image(theme.icons.tone(block.tone), font: theme.fonts.headline))
        icon.tintColor = tint
        icon.hugHorizontally()
        let texts = UIStackView(axis: .vertical, spacing: theme.spacing.xxs)
        if let title = block.title, !title.isEmpty {
            texts.addArrangedSubview(UILabel(font: theme.fonts.headline, color: theme.colors.textPrimary, lines: 0, text: title))
        }
        let text = UILabel(font: theme.fonts.callout, color: theme.colors.textPrimary, lines: 0)
        text.attributedText = MarkdownRenderer(theme: theme, font: theme.fonts.callout).attributed(block.text)
        texts.addArrangedSubview(text)
        if let actionTitle = block.actionTitle {
            let button = AssistantButton(title: actionTitle, style: .plain, theme: theme) { context.send(.open(itemId: context.itemId)) }
            button.isEnabled = context.state.isEnabled
            texts.addArrangedSubview(button)
        }
        let row = UIStackView(axis: .horizontal, spacing: theme.spacing.m, alignment: .firstBaseline, arrangedSubviews: [icon, texts])
        addSubview(row)
        row.pinEdges(to: self, insets: UIEdgeInsets(all: theme.spacing.cardPadding))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// A preview of items (name and value) and one button that leads on.
final class OfferView: UIView {
    init(block: OfferBlock, context: BlockContext) {
        super.init(frame: .zero)
        let theme = context.theme
        let stack = UIStackView(axis: .vertical, spacing: 0)
        for (index, item) in block.items.enumerated() {
            if index > 0 { stack.addArrangedSubview(HairlineView(color: theme.colors.separator)) }
            let title = UILabel(font: theme.fonts.body, color: theme.colors.textPrimary, lines: 1, text: item.title)
            let texts = UIStackView(axis: .vertical, spacing: 0, arrangedSubviews: [title])
            if let detail = item.detail {
                texts.addArrangedSubview(UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, text: detail))
            }
            let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center, arrangedSubviews: [texts])
            if let value = item.value {
                let amount = UILabel(font: theme.fonts.digits, color: theme.colors.textSecondary,
                                     text: context.format(value, isPrivate: item.isPrivate))
                amount.hugHorizontally()
                row.addArrangedSubview(amount)
            }
            row.isLayoutMarginsRelativeArrangement = true
            row.directionalLayoutMargins = NSDirectionalEdgeInsets(top: theme.spacing.s, leading: 0, bottom: theme.spacing.s, trailing: 0)
            stack.addArrangedSubview(row)
        }
        if let more = block.moreCount, more > 0 {
            stack.addArrangedSubview(UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, text: theme.strings.more(more)))
        }
        let button = AssistantButton(title: block.buttonTitle, style: .primary, theme: theme, icon: nil) {
            context.send(.open(itemId: context.itemId))
        }
        button.isEnabled = context.state.isEnabled
        button.setLoading(context.state.isBusy)
        stack.addArrangedSubview(button)
        stack.setCustomSpacing(theme.spacing.m, after: stack.arrangedSubviews[max(stack.arrangedSubviews.count - 2, 0)])
        addSubview(stack)
        stack.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
#endif
