#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// What a block view gets: the theme, the block's state, and a way to send actions.
/// Custom block renderers receive it too.
@MainActor
public struct BlockContext {
    public let theme: AssistantTheme
    public let itemId: String
    public let state: BlockState
    /// True while the app's privacy mode hides private values.
    public let hidesPrivateValues: Bool
    let sendAction: (ChatAction) -> Void
    let input: BlockInputStore
    /// For alerts a block shows, such as the confirmation phrase.
    weak var presenter: UIViewController?

    /// Sends an action of a custom block.
    public func send(_ name: String, value: JSONValue = .null) {
        sendAction(.custom(itemId: itemId, name: name, value: value))
    }

    func send(_ action: ChatAction) { sendAction(action) }

    func format(_ value: ChatValue, isPrivate: Bool?) -> String {
        hidesPrivateValues && isPrivate == true ? theme.strings.hiddenValue : theme.formatter.string(value)
    }
}

/// Input a user is still making in a block (multiple-choice picks, form values), by item id.
/// It lives in the chat screen, so it survives cell reuse while the user scrolls.
@MainActor
final class BlockInputStore {
    var picks: [String: [String]] = [:]
    var forms: [String: [String: JSONValue]] = [:]

    func clear(_ itemId: String) {
        picks[itemId] = nil
        forms[itemId] = nil
    }
}

/// A rounded card: optional header (icon tile, title, subtitle), content, optional footer.
final class BlockCardView: BorderedView {
    let stack: UIStackView

    init(theme: AssistantTheme, title: String?, subtitle: String? = nil, icon: String? = nil, iconColor: UIColor? = nil,
         footer: String? = nil, content: UIView) {
        stack = UIStackView(axis: .vertical, spacing: theme.spacing.m)
        super.init(frame: .zero)
        backgroundColor = theme.colors.surface
        roundCorners(theme.radius.card)
        borderColor = theme.colors.cardBorder
        if title?.isEmpty == false || icon != nil {
            stack.addArrangedSubview(Self.header(theme: theme, title: title, subtitle: subtitle, icon: icon, iconColor: iconColor))
        }
        stack.addArrangedSubview(content)
        if let footer, !footer.isEmpty {
            let label = UILabel(font: theme.fonts.caption, color: theme.colors.textTertiary, lines: 0, text: footer)
            stack.addArrangedSubview(label)
            stack.setCustomSpacing(theme.spacing.s, after: content)
        }
        addSubview(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(all: theme.spacing.cardPadding))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    static func header(theme: AssistantTheme, title: String?, subtitle: String?, icon: String?, iconColor: UIColor?) -> UIView {
        let titleLabel = UILabel(font: theme.fonts.headline, color: theme.colors.textPrimary, lines: 0, text: title)
        titleLabel.accessibilityTraits = .header
        let texts = UIStackView(axis: .vertical, spacing: 1, arrangedSubviews: [titleLabel])
        if let subtitle, !subtitle.isEmpty {
            texts.addArrangedSubview(UILabel(font: theme.fonts.caption, color: theme.colors.textSecondary, lines: 0, text: subtitle))
        }
        guard let icon else { return texts }
        return UIStackView(axis: .horizontal, spacing: theme.spacing.m, alignment: .center,
                           arrangedSubviews: [IconTile(theme: theme, icon: icon, color: iconColor ?? theme.colors.accent), texts])
    }
}

/// A rounded square with an icon, for card headers.
final class IconTile: UIView {
    init(theme: AssistantTheme, icon: String, color: UIColor, size: CGFloat? = nil) {
        super.init(frame: .zero)
        let side = size ?? theme.sizes.iconTile
        backgroundColor = color
        roundCorners(side * 0.28)
        let image = UIImageView(image: theme.icons.image(icon, font: .systemFont(ofSize: side * 0.5, weight: .semibold)))
        image.tintColor = theme.colors.onAccent
        image.contentMode = .center
        addSubview(image)
        image.pinEdges(to: self)
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([widthAnchor.constraint(equalToConstant: side), heightAnchor.constraint(equalToConstant: side)])
        hugHorizontally()
        // Decoration: VoiceOver would read the symbol's name.
        isAccessibilityElement = false
        accessibilityElementsHidden = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// Builds the view for a block. Custom blocks use the renderers the app registered.
@MainActor
enum BlockViewFactory {
    static func makeView(for block: ChatBlock, context: BlockContext,
                         custom: [String: (CustomBlock, BlockContext) -> UIView]) -> UIView {
        let theme = context.theme
        switch block {
        case let .markdown(markdown):
            let text = MarkdownTextView(theme: theme, onLink: { context.send(.link($0)) })
            text.attributedText = MarkdownRenderer(theme: theme).attributed(markdown.text)
            return BlockCardView(theme: theme, title: markdown.title, content: text)
        case let .kpis(kpis):
            return BlockCardView(theme: theme, title: kpis.title, footer: kpis.footer, content: KPIGridView(block: kpis, context: context))
        case let .table(table):
            return BlockCardView(theme: theme, title: table.title, footer: table.footer, content: TableGridView(block: table, context: context))
        case let .chart(chart):
            return BlockCardView(theme: theme, title: chart.title, footer: chart.footer, content: ChartBlockView(block: chart, context: context))
        case let .notice(notice):
            return NoticeView(block: notice, context: context)
        case let .offer(offer):
            return BlockCardView(theme: theme, title: offer.title, subtitle: offer.message, icon: offer.icon,
                                 content: OfferView(block: offer, context: context))
        case let .choices(choices):
            return BlockCardView(theme: theme, title: choices.question, content: ChoicesView(block: choices, context: context))
        case let .form(form):
            return BlockCardView(theme: theme, title: form.title, subtitle: form.message, content: FormBlockView(block: form, context: context))
        case let .rating(rating):
            return BlockCardView(theme: theme, title: rating.question, content: RatingView(block: rating, context: context))
        case let .approval(approval):
            return ApprovalCardView(block: approval, context: context)
        case let .custom(block):
            if let renderer = custom[block.type] { return renderer(block, context) }
            let label = UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, lines: 0, text: block.type)
            return BlockCardView(theme: theme, title: nil, content: label)
        }
    }
}
#endif
