#if canImport(UIKit)
import UIKit

/// Suggested replies above a growing text field with a send / stop button inside it.
/// The field is Liquid Glass on iOS 26 (`layout.composerStyle = .glass`), or a filled capsule.
final class ComposerView: UIView, UITextViewDelegate {
    var onSend: ((String) -> Void)?
    var onStop: (() -> Void)?
    var onSuggestion: ((String) -> Void)?

    private let theme: AssistantTheme
    private let suggestionsScroll = UIScrollView()
    private let suggestionsStack: UIStackView
    private let field: UIVisualEffectView
    private let textView = UITextView()
    private let placeholderLabel: UILabel
    private let sendButton = UIButton(type: .system)
    private var heightConstraint: NSLayoutConstraint!
    private var isStreaming = false
    private var canSend = true
    private var suggestions: [String] = []

    init(theme: AssistantTheme) {
        self.theme = theme
        suggestionsStack = UIStackView(axis: .horizontal, spacing: theme.spacing.s)
        placeholderLabel = UILabel(font: theme.fonts.body, color: theme.colors.textTertiary, text: theme.strings.placeholder)
        field = Self.makeField(theme: theme)
        super.init(frame: .zero)
        backgroundColor = theme.layout.composerStyle == .filled ? theme.colors.background : .clear

        suggestionsScroll.showsHorizontalScrollIndicator = false
        suggestionsScroll.addSubview(suggestionsStack)
        suggestionsStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            suggestionsStack.topAnchor.constraint(equalTo: suggestionsScroll.contentLayoutGuide.topAnchor),
            suggestionsStack.bottomAnchor.constraint(equalTo: suggestionsScroll.contentLayoutGuide.bottomAnchor),
            suggestionsStack.leadingAnchor.constraint(equalTo: suggestionsScroll.contentLayoutGuide.leadingAnchor, constant: theme.spacing.screenInset),
            suggestionsStack.trailingAnchor.constraint(equalTo: suggestionsScroll.contentLayoutGuide.trailingAnchor, constant: -theme.spacing.screenInset),
            suggestionsStack.heightAnchor.constraint(equalTo: suggestionsScroll.frameLayoutGuide.heightAnchor),
        ])

        textView.font = theme.fonts.body
        textView.adjustsFontForContentSizeCategory = true
        textView.textColor = theme.colors.textPrimary
        textView.tintColor = theme.colors.accent
        textView.backgroundColor = .clear
        let vertical = (theme.sizes.sendButton + theme.spacing.s - theme.fonts.body.lineHeight) / 2
        textView.textContainerInset = UIEdgeInsets(top: vertical, left: theme.spacing.m, bottom: vertical, right: 0)
        textView.textContainer.lineFragmentPadding = 0
        textView.delegate = self
        textView.accessibilityLabel = theme.strings.placeholder
        textView.addSubview(placeholderLabel)
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            placeholderLabel.topAnchor.constraint(equalTo: textView.topAnchor, constant: vertical),
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.leadingAnchor, constant: theme.spacing.m),
        ])
        heightConstraint = textView.heightAnchor.constraint(equalToConstant: minHeight)
        heightConstraint.isActive = true

        sendButton.addAction(UIAction { [weak self] _ in self?.tapSend() }, for: .touchUpInside)
        sendButton.tintColor = theme.colors.accent
        sendButton.hugHorizontally()
        NSLayoutConstraint.activate([
            sendButton.widthAnchor.constraint(equalToConstant: theme.sizes.sendButton),
            sendButton.heightAnchor.constraint(equalToConstant: theme.sizes.sendButton),
        ])

        let fieldRow = UIStackView(axis: .horizontal, spacing: theme.spacing.xs, alignment: .bottom, arrangedSubviews: [textView, sendButton])
        fieldRow.isLayoutMarginsRelativeArrangement = true
        fieldRow.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: theme.spacing.xs, trailing: theme.spacing.xs)
        field.contentView.addSubview(fieldRow)
        fieldRow.pinEdges(to: field.contentView)

        let fieldContainer = UIView()
        fieldContainer.addSubview(field)
        field.pinEdges(to: fieldContainer, insets: UIEdgeInsets(top: 0, left: theme.spacing.screenInset, bottom: theme.spacing.s, right: theme.spacing.screenInset))

        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.s, arrangedSubviews: [suggestionsScroll, fieldContainer])
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: theme.spacing.s, leading: 0, bottom: 0, trailing: 0)
        addSubview(stack)
        stack.pinEdges(to: self)
        if theme.layout.composerStyle == .filled {
            let separator = HairlineView(color: theme.colors.separator)
            addSubview(separator)
            separator.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                separator.topAnchor.constraint(equalTo: topAnchor),
                separator.leadingAnchor.constraint(equalTo: leadingAnchor),
                separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            ])
        }
        configure(suggestions: [], isStreaming: false, canSend: true)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private var minHeight: CGFloat { theme.sizes.sendButton + theme.spacing.s }

    private static func makeField(theme: AssistantTheme) -> UIVisualEffectView {
        if theme.layout.composerStyle == .glass, #available(iOS 26.0, *) {
            let glass = UIGlassEffect()
            glass.isInteractive = true
            let view = UIVisualEffectView(effect: glass)
            view.cornerConfiguration = .capsule(maximumRadius: (theme.sizes.sendButton + theme.spacing.s) / 2)
            return view
        }
        let view = UIVisualEffectView(effect: nil)
        view.backgroundColor = theme.colors.surface
        view.roundCorners((theme.sizes.sendButton + theme.spacing.s) / 2)
        view.clipsToBounds = true
        return view
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if #unavailable(iOS 26.0) { field.layer.cornerRadius = min(minHeight / 2, field.bounds.height / 2) }
    }

    var text: String {
        get { textView.text }
        set {
            textView.text = newValue
            textViewDidChange(textView)
        }
    }

    func focus() { textView.becomeFirstResponder() }

    func configure(suggestions: [String], isStreaming: Bool, canSend: Bool) {
        self.isStreaming = isStreaming
        self.canSend = canSend
        if suggestions != self.suggestions {
            self.suggestions = suggestions
            suggestionsStack.removeAllArrangedSubviews()
            for suggestion in suggestions {
                var configuration = UIButton.Configuration.tinted()
                configuration.baseForegroundColor = theme.colors.accent
                configuration.baseBackgroundColor = theme.colors.accent
                configuration.cornerStyle = .capsule
                configuration.contentInsets = NSDirectionalEdgeInsets(top: theme.spacing.s, leading: theme.spacing.m,
                                                                      bottom: theme.spacing.s, trailing: theme.spacing.m)
                configuration.attributedTitle = AttributedString(suggestion, attributes: AttributeContainer([.font: theme.fonts.callout]))
                suggestionsStack.addArrangedSubview(UIButton(configuration: configuration, primaryAction: UIAction { [weak self] _ in
                    self?.onSuggestion?(suggestion)
                }))
            }
            suggestionsScroll.setContentOffset(.zero, animated: false)
        }
        suggestionsScroll.isHidden = suggestions.isEmpty || isStreaming || !theme.layout.showsSuggestions
        let icon = isStreaming ? theme.icons.stop : theme.icons.send
        sendButton.setImage(theme.icons.image(icon, font: .systemFont(ofSize: theme.sizes.sendButton * 0.85, weight: .regular)), for: .normal)
        sendButton.accessibilityLabel = isStreaming ? theme.strings.stop : theme.strings.send
        textView.isEditable = canSend || isStreaming
        updateSendEnabled()
    }

    private func tapSend() {
        if isStreaming {
            onStop?()
        } else {
            onSend?(textView.text)
        }
    }

    private func updateSendEnabled() {
        sendButton.isEnabled = isStreaming || (canSend && !textView.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }

    func textViewDidChange(_ textView: UITextView) {
        placeholderLabel.isHidden = !textView.text.isEmpty
        let width = textView.bounds.width > 0 ? textView.bounds.width : 280
        let fitting = textView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let maxHeight = theme.fonts.body.lineHeight * CGFloat(theme.sizes.composerMaxLines) + textView.textContainerInset.top * 2
        heightConstraint.constant = min(max(fitting, minHeight), maxHeight)
        textView.isScrollEnabled = fitting > maxHeight
        updateSendEnabled()
    }
}
#endif
