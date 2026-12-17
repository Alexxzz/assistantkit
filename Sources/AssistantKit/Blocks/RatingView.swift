#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A rating: two thumbs, five stars, five faces or ten numbers. A tap sends at once; afterwards the rating
/// stays shown.
final class RatingView: UIView {
    private let block: RatingBlock
    private let context: BlockContext
    private var buttons: [UIButton] = []

    init(block: RatingBlock, context: BlockContext) {
        self.block = block
        self.context = context
        super.init(frame: .zero)
        let theme = context.theme
        let chosen = context.state.answer.first.flatMap(Int.init)

        for value in block.scale.range {
            let button = UIButton(configuration: configuration(for: value, chosen: chosen))
            // Not `isEnabled`: a disabled button turns gray and hides the answer.
            button.isUserInteractionEnabled = context.state.isEnabled
            if !context.state.isEnabled, value != chosen { button.alpha = chosen == nil ? 0.5 : 0.45 }
            button.accessibilityLabel = accessibilityText(value)
            if value == chosen { button.accessibilityTraits.insert(.selected) }
            button.addAction(UIAction { [weak self] _ in self?.rate(value) }, for: .touchUpInside)
            buttons.append(button)
        }

        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.xs)
        if block.scale == .ten {
            for row in [Array(buttons.prefix(5)), Array(buttons.suffix(5))] {
                stack.addArrangedSubview(UIStackView(axis: .horizontal, spacing: theme.spacing.s, distribution: .fillEqually, arrangedSubviews: row))
            }
        } else {
            let row = UIStackView(axis: .horizontal, spacing: block.scale == .thumbs ? theme.spacing.m : theme.spacing.xs,
                                  distribution: .fillEqually, arrangedSubviews: buttons)
            stack.addArrangedSubview(row)
        }
        if block.lowLabel != nil || block.highLabel != nil {
            let low = UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, text: block.lowLabel)
            let high = UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, text: block.highLabel)
            high.textAlignment = .right
            stack.addArrangedSubview(UIStackView(axis: .horizontal, spacing: theme.spacing.s, distribution: .fillEqually, arrangedSubviews: [low, high]))
        }
        addSubview(stack)
        stack.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func rate(_ value: Int) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        for (index, button) in buttons.enumerated() {
            button.configuration = configuration(for: block.scale.range.lowerBound + index, chosen: value)
        }
        context.send(.rate(itemId: context.itemId, value: value))
    }

    private func configuration(for value: Int, chosen: Int?) -> UIButton.Configuration {
        let theme = context.theme
        let accent = theme.colors.accent
        var configuration: UIButton.Configuration
        switch block.scale {
        case .stars:
            // Stars fill up to the chosen one.
            let filled = chosen.map { value <= $0 } ?? false
            configuration = .plain()
            configuration.image = theme.icons.image(filled ? theme.icons.starFilled : theme.icons.star, font: theme.fonts.title)
            configuration.baseForegroundColor = filled ? theme.colors.warning : theme.colors.textTertiary
        case .thumbs:
            let isChosen = chosen == value
            configuration = isChosen ? .filled() : .gray()
            configuration.image = theme.icons.image(value == 2 ? theme.icons.thumbsUp : theme.icons.thumbsDown, font: theme.fonts.title)
            configuration.baseBackgroundColor = isChosen ? accent : theme.colors.surfaceSecondary
            configuration.baseForegroundColor = isChosen ? theme.colors.onAccent : theme.colors.textPrimary
            configuration.contentInsets = NSDirectionalEdgeInsets(top: theme.spacing.m, leading: 0, bottom: theme.spacing.m, trailing: 0)
        case .faces:
            let isChosen = chosen == value
            configuration = isChosen ? .filled() : .gray()
            let faces = theme.icons.faces
            configuration.image = theme.icons.image(faces[min(value - 1, faces.count - 1)], font: theme.fonts.headline)
            configuration.baseBackgroundColor = isChosen ? accent : theme.colors.surfaceSecondary
            configuration.baseForegroundColor = isChosen ? theme.colors.onAccent : theme.colors.textSecondary
            configuration.contentInsets = NSDirectionalEdgeInsets(top: theme.spacing.s, leading: 0, bottom: theme.spacing.s, trailing: 0)
        case .ten:
            let isChosen = chosen == value
            configuration = isChosen ? .filled() : .gray()
            configuration.attributedTitle = AttributedString("\(value)", attributes: AttributeContainer([.font: theme.fonts.calloutBold]))
            configuration.baseBackgroundColor = isChosen ? accent : theme.colors.surfaceSecondary
            configuration.baseForegroundColor = isChosen ? theme.colors.onAccent : theme.colors.textPrimary
        }
        configuration.cornerStyle = .medium
        return configuration
    }

    private func accessibilityText(_ value: Int) -> String {
        switch block.scale {
        case .thumbs: return value == 2 ? "Thumbs up" : "Thumbs down"
        default: return "\(value) of \(block.scale.range.upperBound)"
        }
    }
}
#endif
