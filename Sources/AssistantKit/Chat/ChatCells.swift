#if canImport(UIKit)
import AssistantKitCore
import UIKit

class ChatBaseCell: UITableViewCell {
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .clear
        selectionStyle = .none
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// A user message in a bubble on the right, or an assistant answer: full-width Markdown (plain style) or a
/// bubble on the left (bubble style).
final class MessageCell: ChatBaseCell {
    static let reuseId = "AssistantKit.MessageCell"

    private var theme: AssistantTheme?
    private var markdown: MarkdownStackView?
    private let bubble = UIView()
    private var userConstraints: [NSLayoutConstraint] = []
    private var assistantBubbleConstraints: [NSLayoutConstraint] = []
    private var assistantPlainConstraints: [NSLayoutConstraint] = []

    func configure(text: String, isUser: Bool, isStreaming: Bool, theme: AssistantTheme, onLink: @escaping (URL) -> Void) {
        if self.theme == nil { build(theme: theme, onLink: onLink) }
        guard let markdown else { return }
        let bubbleStyle = isUser || theme.layout.assistantStyle == .bubble
        let color = isUser ? theme.colors.userText : theme.colors.assistantText
        if isUser {
            markdown.configure([.text(NSAttributedString(string: text, attributes: [.font: theme.fonts.body, .foregroundColor: color]))])
        } else {
            markdown.configure(MarkdownRenderer(theme: theme, color: color).segments(text))
        }
        bubble.backgroundColor = isUser ? theme.colors.userBubble : (bubbleStyle ? theme.colors.assistantBubble : .clear)
        let padding = bubbleStyle ? theme.spacing.bubblePadding : .zero
        bubble.layoutMargins = padding
        let wanted = isUser ? userConstraints : (bubbleStyle ? assistantBubbleConstraints : assistantPlainConstraints)
        NSLayoutConstraint.deactivate(userConstraints + assistantBubbleConstraints + assistantPlainConstraints)
        NSLayoutConstraint.activate(wanted)
        accessibilityLabel = (isUser ? theme.strings.you : theme.strings.assistant) + ": " + text
        accessibilityTraits = isStreaming ? .updatesFrequently : []
    }

    private func build(theme: AssistantTheme, onLink: @escaping (URL) -> Void) {
        self.theme = theme
        let markdown = MarkdownStackView(theme: theme, onLink: onLink)
        self.markdown = markdown
        bubble.roundCorners(theme.radius.bubble)
        bubble.addSubview(markdown)
        contentView.addSubview(bubble)
        markdown.translatesAutoresizingMaskIntoConstraints = false
        bubble.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            markdown.topAnchor.constraint(equalTo: bubble.layoutMarginsGuide.topAnchor),
            markdown.bottomAnchor.constraint(equalTo: bubble.layoutMarginsGuide.bottomAnchor),
            markdown.leadingAnchor.constraint(equalTo: bubble.layoutMarginsGuide.leadingAnchor),
            markdown.trailingAnchor.constraint(equalTo: bubble.layoutMarginsGuide.trailingAnchor),
            bubble.topAnchor.constraint(equalTo: contentView.topAnchor, constant: theme.spacing.rowGap),
            bubble.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -theme.spacing.rowGap),
        ])
        let inset = theme.spacing.screenInset
        // A bubble keeps the far side free, so bubbles read as left or right; plain text uses the full width.
        let maxWidth = theme.sizes.bubbleMaxWidth
        userConstraints = [
            bubble.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -inset),
            bubble.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: maxWidth),
        ]
        assistantBubbleConstraints = [
            bubble.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: inset),
            bubble.widthAnchor.constraint(lessThanOrEqualTo: contentView.widthAnchor, multiplier: maxWidth),
        ]
        assistantPlainConstraints = [
            bubble.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: inset),
            bubble.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -inset),
        ]
    }
}

/// A rich block in the chat, inside the screen margins.
final class BlockCell: ChatBaseCell {
    static let reuseId = "AssistantKit.BlockCell"
    private var content: UIView?

    func configure(_ view: UIView, theme: AssistantTheme) {
        content?.removeFromSuperview()
        contentView.addSubview(view)
        view.pinEdges(to: contentView, insets: UIEdgeInsets(top: theme.spacing.rowGap + theme.spacing.xs, left: theme.spacing.screenInset,
                                                            bottom: theme.spacing.rowGap + theme.spacing.xs, right: theme.spacing.screenInset))
        content = view
    }
}

/// A small line with an icon about what the assistant looked at.
final class ActivityCell: ChatBaseCell {
    static let reuseId = "AssistantKit.ActivityCell"
    private let icon = UIImageView()
    private let label = UILabel()
    private var built = false

    func configure(_ text: String, theme: AssistantTheme) {
        if !built {
            built = true
            icon.image = theme.icons.image(theme.icons.activity, font: theme.fonts.caption)
            icon.tintColor = theme.colors.textSecondary
            icon.hugHorizontally()
            label.font = theme.fonts.caption
            label.textColor = theme.colors.textSecondary
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            let stack = UIStackView(axis: .horizontal, spacing: theme.spacing.xs, alignment: .firstBaseline, arrangedSubviews: [icon, label])
            contentView.addSubview(stack)
            stack.pinEdges(to: contentView, insets: UIEdgeInsets(top: theme.spacing.xs, left: theme.spacing.screenInset,
                                                                bottom: theme.spacing.xs, right: theme.spacing.screenInset))
        }
        label.text = text
    }
}

/// Three pulsing dots in a bubble while the assistant has not started its answer.
final class TypingCell: ChatBaseCell {
    static let reuseId = "AssistantKit.TypingCell"
    private var dots: [UIView] = []

    func configure(theme: AssistantTheme) {
        guard dots.isEmpty else { return }
        isAccessibilityElement = true
        accessibilityLabel = theme.strings.typing
        let bubble = UIView()
        bubble.backgroundColor = theme.colors.assistantBubble
        bubble.roundCorners(theme.radius.bubble)
        let size = theme.sizes.typingDot
        dots = (0..<3).map { _ in
            let dot = UIView()
            dot.backgroundColor = theme.colors.textTertiary
            dot.layer.cornerRadius = size / 2
            dot.widthAnchor.constraint(equalToConstant: size).isActive = true
            dot.heightAnchor.constraint(equalToConstant: size).isActive = true
            return dot
        }
        let stack = UIStackView(axis: .horizontal, spacing: theme.spacing.xs, alignment: .center, arrangedSubviews: dots)
        bubble.addSubview(stack)
        stack.pinEdges(to: bubble, insets: UIEdgeInsets(top: theme.spacing.m, left: theme.spacing.m + 2, bottom: theme.spacing.m, right: theme.spacing.m + 2))
        contentView.addSubview(bubble)
        bubble.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            bubble.topAnchor.constraint(equalTo: contentView.topAnchor, constant: theme.spacing.rowGap),
            bubble.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -theme.spacing.rowGap),
            bubble.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: theme.spacing.screenInset),
        ])
        animate()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        animate()
    }

    private func animate() {
        guard window != nil, !UIAccessibility.isReduceMotionEnabled else { return }
        for (index, dot) in dots.enumerated() {
            dot.layer.removeAllAnimations()
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.3
            pulse.duration = 0.6
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.beginTime = CACurrentMediaTime() + Double(index) * 0.2
            dot.layer.add(pulse, forKey: "pulse")
        }
    }
}

/// A spinner with a line ("Checking totals"), or an error line with an optional button.
final class StatusCell: ChatBaseCell {
    static let reuseId = "AssistantKit.StatusCell"
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let icon = UIImageView()
    private let label = UILabel()
    private var button: AssistantButton?
    private var stack: UIStackView?

    func configure(text: String, isError: Bool, actionTitle: String?, theme: AssistantTheme, onAction: @escaping () -> Void) {
        if stack == nil {
            label.font = theme.fonts.callout
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            spinner.hugHorizontally()
            icon.hugHorizontally()
            icon.image = theme.icons.image(theme.icons.failed, font: theme.fonts.callout)
            icon.tintColor = theme.colors.destructive
            let row = UIStackView(axis: .horizontal, spacing: theme.spacing.s, alignment: .center, arrangedSubviews: [spinner, icon, label])
            let stack = UIStackView(axis: .vertical, spacing: theme.spacing.xs, alignment: .leading, arrangedSubviews: [row])
            contentView.addSubview(stack)
            stack.pinEdges(to: contentView, insets: UIEdgeInsets(top: theme.spacing.s, left: theme.spacing.screenInset,
                                                                bottom: theme.spacing.s, right: theme.spacing.screenInset))
            self.stack = stack
        }
        label.text = text
        label.textColor = isError ? theme.colors.destructive : theme.colors.textSecondary
        icon.isHidden = !isError
        spinner.isHidden = isError
        if isError { spinner.stopAnimating() } else { spinner.startAnimating() }
        button?.removeFromSuperview()
        button = nil
        if let actionTitle {
            let button = AssistantButton(title: actionTitle, style: .plain, theme: theme, action: onAction)
            stack?.addArrangedSubview(button)
            self.button = button
        }
    }
}

/// A small centered time above a run of messages.
final class TimeCell: ChatBaseCell {
    static let reuseId = "AssistantKit.TimeCell"
    private let label = UILabel()
    private var built = false

    func configure(_ text: String, theme: AssistantTheme) {
        if !built {
            built = true
            label.font = theme.fonts.captionBold
            label.textColor = theme.colors.textSecondary
            label.textAlignment = .center
            label.adjustsFontForContentSizeCategory = true
            contentView.addSubview(label)
            label.pinEdges(to: contentView, insets: UIEdgeInsets(top: theme.spacing.m, left: theme.spacing.screenInset,
                                                                bottom: theme.spacing.xs, right: theme.spacing.screenInset))
        }
        label.text = text
    }
}
#endif
