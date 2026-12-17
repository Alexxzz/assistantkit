#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A question's answers as full-width rows or compact chips. One answer sends at once. With `multiple`,
/// taps toggle check marks and Send sends them. After the answer, the chosen options stay highlighted.
final class ChoicesView: UIView {
    private let block: ChoicesBlock
    private let context: BlockContext
    private var controls: [(value: String, control: OptionControl)] = []
    private var sendButton: AssistantButton?

    init(block: ChoicesBlock, context: BlockContext) {
        self.block = block
        self.context = context
        super.init(frame: .zero)
        let theme = context.theme
        let isMultiple = block.multiple == true
        let answered = Set(context.state.answer)
        let picked = context.input.picks[context.itemId] ?? []

        var options = block.options.map { (option: $0, value: $0.reply) }
        if block.allowsOther == true {
            // A typed answer shows as an extra chosen option.
            for typed in answered where !block.options.contains(where: { $0.reply == typed }) {
                options.append((ChoicesBlock.Option(label: typed, icon: theme.icons.other), typed))
            }
        }
        for (option, value) in options {
            let control = OptionControl(option: option, style: block.style ?? .list, isMultiple: isMultiple, theme: theme)
            control.isChosen = answered.contains(value) || picked.contains(value)
            control.isEnabled = context.state.isEnabled
            control.isDimmed = !answered.isEmpty && !answered.contains(value)
            control.addAction(UIAction { [weak self] _ in self?.tap(value) }, for: .touchUpInside)
            controls.append((value, control))
        }
        if block.allowsOther == true, context.state.isEnabled, !isMultiple {
            let other = OptionControl(option: .init(label: theme.strings.other, icon: theme.icons.other), style: block.style ?? .list,
                                      isMultiple: false, theme: theme)
            other.addAction(UIAction { [weak self] _ in self?.askOther() }, for: .touchUpInside)
            controls.append(("", other))
        }

        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.s)
        if block.style == .chips {
            let flow = FlowLayoutView()
            flow.spacing = theme.spacing.s
            flow.lineSpacing = theme.spacing.s
            flow.setViews(controls.map(\.control))
            stack.addArrangedSubview(flow)
        } else {
            controls.forEach { stack.addArrangedSubview($0.control) }
        }
        if isMultiple, context.state.isEnabled {
            let send = AssistantButton(title: theme.strings.submit, style: .primary, theme: theme) { [weak self] in self?.submit() }
            send.isEnabled = !picked.isEmpty
            send.setLoading(context.state.isBusy)
            stack.setCustomSpacing(theme.spacing.m, after: stack.arrangedSubviews.last ?? stack)
            stack.addArrangedSubview(send)
            sendButton = send
        }
        addSubview(stack)
        stack.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func tap(_ value: String) {
        guard block.multiple == true else {
            UISelectionFeedbackGenerator().selectionChanged()
            controls.first { $0.value == value }?.control.isChosen = true
            context.send(.choose(itemId: context.itemId, values: [value]))
            return
        }
        var picks = context.input.picks[context.itemId] ?? []
        if let index = picks.firstIndex(of: value) { picks.remove(at: index) } else { picks.append(value) }
        context.input.picks[context.itemId] = picks
        UISelectionFeedbackGenerator().selectionChanged()
        for (option, control) in controls { control.isChosen = picks.contains(option) }
        sendButton?.isEnabled = !picks.isEmpty
    }

    private func submit() {
        // Keep the options' order, not the tap order.
        let picks = context.input.picks[context.itemId] ?? []
        let values = controls.map(\.value).filter { picks.contains($0) }
        guard !values.isEmpty else { return }
        context.input.clear(context.itemId)
        context.send(.choose(itemId: context.itemId, values: values))
    }

    private func askOther() {
        let theme = context.theme
        let alert = UIAlertController(title: theme.strings.otherTitle, message: block.question, preferredStyle: .alert)
        alert.addTextField { $0.autocapitalizationType = .sentences }
        alert.addAction(UIAlertAction(title: theme.strings.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: theme.strings.submit, style: .default) { [context, weak alert] _ in
            let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !text.isEmpty else { return }
            context.send(.choose(itemId: context.itemId, values: [text]))
        })
        context.presenter?.present(alert, animated: true)
    }
}

/// One answer: a row with an optional icon and detail line, or a capsule chip.
final class OptionControl: UIControl {
    private let theme: AssistantTheme
    private let style: ChoicesBlock.Style
    private let isMultiple: Bool
    private let titleLabel: UILabel
    private let detailLabel: UILabel?
    private let iconView = UIImageView()
    private let indicator = UIImageView()
    private let iconName: String?
    private let restingBackground: UIColor

    var isChosen = false {
        didSet { update() }
    }

    var isDimmed = false {
        didSet { update() }
    }

    override var isEnabled: Bool {
        didSet { update() }
    }

    override var isHighlighted: Bool {
        didSet { UIView.animate(withDuration: 0.12) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity } }
    }

    init(option: ChoicesBlock.Option, style: ChoicesBlock.Style, isMultiple: Bool, theme: AssistantTheme, background: UIColor? = nil) {
        self.theme = theme
        restingBackground = background ?? theme.colors.surfaceSecondary
        self.style = style
        self.isMultiple = isMultiple
        iconName = option.icon
        titleLabel = UILabel(font: theme.fonts.callout, color: theme.colors.textPrimary, lines: style == .chips ? 1 : 0, text: option.label)
        detailLabel = style == .list ? option.detail.map { UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, lines: 0, text: $0) } : nil
        super.init(frame: .zero)

        let texts = UIStackView(axis: .vertical, spacing: 1, arrangedSubviews: [titleLabel] + (detailLabel.map { [$0] } ?? []))
        texts.isUserInteractionEnabled = false
        let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center)
        row.isUserInteractionEnabled = false
        if let icon = option.icon {
            iconView.image = theme.icons.image(icon, font: theme.fonts.callout)
            iconView.hugHorizontally()
            row.addArrangedSubview(iconView)
        }
        row.addArrangedSubview(texts)
        if style == .list {
            indicator.hugHorizontally()
            indicator.contentMode = .center
            row.addArrangedSubview(indicator)
        }
        addSubview(row)
        if style == .chips {
            row.pinEdges(to: self, insets: UIEdgeInsets(top: theme.spacing.s, left: theme.spacing.m, bottom: theme.spacing.s, right: theme.spacing.m))
        } else {
            row.pinEdges(to: self, insets: UIEdgeInsets(top: theme.spacing.m, left: theme.spacing.m, bottom: theme.spacing.m, right: theme.spacing.m))
            heightAnchor.constraint(greaterThanOrEqualToConstant: theme.sizes.buttonHeight).isActive = true
        }
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        isAccessibilityElement = true
        accessibilityLabel = [option.label, option.detail].compactMap { $0 }.joined(separator: ", ")
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in self.update() }
        update()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = style == .chips ? bounds.height / 2 : theme.radius.medium
    }

    private func update() {
        let colors = theme.colors
        let accent = colors.accent
        backgroundColor = isChosen ? accent.withAlphaComponent(0.14) : restingBackground
        layer.borderColor = (isChosen ? accent : UIColor.clear).resolvedColor(with: traitCollection).cgColor
        titleLabel.textColor = isChosen ? accent : colors.textPrimary
        // Chips keep one weight: they are measured once, and a bolder chosen title would not fit.
        titleLabel.font = isChosen && style == .list ? theme.fonts.calloutBold : theme.fonts.callout
        iconView.tintColor = isChosen ? accent : colors.textSecondary
        let symbol: String?
        if isMultiple {
            symbol = isChosen ? theme.icons.checkboxOn : theme.icons.checkboxOff
        } else {
            symbol = isChosen ? theme.icons.checkFilled : (isEnabled ? theme.icons.chevron : nil)
        }
        indicator.image = symbol.flatMap { theme.icons.image($0, font: isChosen ? theme.fonts.headline : theme.fonts.caption) }
        indicator.tintColor = isChosen ? accent : colors.textTertiary
        alpha = isDimmed ? 0.45 : 1
        accessibilityTraits = isChosen ? [.button, .selected] : [.button]
        if !isEnabled { accessibilityTraits.insert(.notEnabled) }
    }
}
#endif
