#if canImport(UIKit)
import UIKit

/// A button in a card: primary (filled accent), secondary (tinted) or plain (text only). It can show a spinner.
final class AssistantButton: UIButton {
    enum Style { case primary, secondary, plain, destructive }

    private let style: Style
    private let theme: AssistantTheme

    init(title: String, style: Style, theme: AssistantTheme, icon: String? = nil, action: @escaping () -> Void) {
        self.style = style
        self.theme = theme
        super.init(frame: .zero)
        var configuration: UIButton.Configuration
        switch style {
        case .primary:
            configuration = .filled()
            configuration.baseBackgroundColor = theme.colors.accent
            configuration.baseForegroundColor = theme.colors.onAccent
        case .secondary:
            configuration = .tinted()
            configuration.baseBackgroundColor = theme.colors.accent
            configuration.baseForegroundColor = theme.colors.accent
        case .destructive:
            configuration = .tinted()
            configuration.baseBackgroundColor = theme.colors.destructive
            configuration.baseForegroundColor = theme.colors.destructive
        case .plain:
            configuration = .plain()
            configuration.baseForegroundColor = theme.colors.accent
            configuration.contentInsets = NSDirectionalEdgeInsets(top: theme.spacing.xs, leading: 0, bottom: theme.spacing.xs, trailing: 0)
        }
        configuration.background.cornerRadius = theme.radius.button
        configuration.cornerStyle = .fixed
        let font = style == .plain ? theme.fonts.callout : theme.fonts.calloutBold
        configuration.attributedTitle = AttributedString(title, attributes: AttributeContainer([.font: font]))
        if let icon {
            configuration.image = theme.icons.image(icon, font: theme.fonts.callout)
            configuration.imagePadding = theme.spacing.xs
        }
        configuration.titleLineBreakMode = .byTruncatingTail
        self.configuration = configuration
        addAction(UIAction { _ in action() }, for: .touchUpInside)
        if style != .plain {
            heightAnchor.constraint(greaterThanOrEqualToConstant: theme.sizes.buttonHeight).isActive = true
        } else {
            contentHorizontalAlignment = .leading
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setLoading(_ loading: Bool) {
        configuration?.showsActivityIndicator = loading
        isUserInteractionEnabled = !loading
    }
}
#endif
