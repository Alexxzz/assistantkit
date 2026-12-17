#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// Every visual value of the chat: colors, fonts, spacing, corner radii, sizes, icons, texts, layout choices and
/// how values are formatted. The defaults follow the system (dynamic colors, Dynamic Type, the app's tint).
/// Change only what your app needs:
///
/// ```swift
/// var theme = AssistantTheme()
/// theme.colors.accent = Theme.colors.accent
/// theme.fonts.body = Theme.fonts.body
/// theme.layout.assistantStyle = .bubble
/// ```
public struct AssistantTheme {
    public var colors = Colors()
    public var fonts = Fonts()
    public var spacing = Spacing()
    public var radius = Radius()
    public var sizes = Sizes()
    public var icons = Icons()
    public var strings = Strings()
    public var layout = Layout()
    public var formatter = ValueFormatter()

    public init() {}

    // MARK: - Colors

    public struct Colors {
        /// Behind the chat.
        public var background: UIColor = .systemBackground
        /// Cards around blocks.
        public var surface: UIColor = .secondarySystemBackground
        /// Tiles, table headers, input fields and unselected options inside a card.
        public var surfaceSecondary: UIColor = .tertiarySystemBackground
        public var textPrimary: UIColor = .label
        public var textSecondary: UIColor = .secondaryLabel
        public var textTertiary: UIColor = .tertiaryLabel
        /// Buttons, links, selected options. Nil uses the app's tint color.
        public var accent: UIColor = .tintColor
        /// Text and icons on `accent`.
        public var onAccent: UIColor = .white
        public var separator: UIColor = .separator
        public var success: UIColor = .systemGreen
        public var warning: UIColor = .systemOrange
        public var destructive: UIColor = .systemRed
        public var info: UIColor = .systemBlue
        public var userBubble: UIColor = .tintColor
        public var userText: UIColor = .white
        /// The assistant's bubble when `layout.assistantStyle` is `.bubble`.
        public var assistantBubble: UIColor = .secondarySystemBackground
        public var assistantText: UIColor = .label
        public var codeBackground: UIColor = .tertiarySystemFill
        /// Background of an added row in an approval.
        public var addedRow: UIColor = .systemGreen.withAlphaComponent(0.12)
        /// Colors of chart series and donut slices, in order.
        public var chartSeries: [UIColor] = [.systemTeal, .systemIndigo, .systemOrange, .systemPink, .systemGreen, .systemPurple,
                                             .systemYellow, .systemBrown]
        /// Card border. Nil draws none.
        public var cardBorder: UIColor? = nil

        public init() {}

        /// A tone's color: notices, statuses and changes.
        public func tone(_ tone: NoticeBlock.Tone) -> UIColor {
            switch tone {
            case .info: return info
            case .success: return success
            case .warning: return warning
            case .error: return destructive
            }
        }
    }

    // MARK: - Fonts

    public struct Fonts {
        public var body: UIFont = .preferredFont(forTextStyle: .body)
        public var bodyBold: UIFont = .preferredFont(forTextStyle: .body).bold
        public var callout: UIFont = .preferredFont(forTextStyle: .callout)
        public var calloutBold: UIFont = .preferredFont(forTextStyle: .callout).bold
        public var caption: UIFont = .preferredFont(forTextStyle: .caption1)
        public var captionBold: UIFont = .preferredFont(forTextStyle: .caption1).bold
        public var headline: UIFont = .preferredFont(forTextStyle: .headline)
        public var title: UIFont = .preferredFont(forTextStyle: .title2).bold
        /// The value of a KPI tile.
        public var kpiValue: UIFont = UIFontMetrics(forTextStyle: .title2)
            .scaledFont(for: .monospacedDigitSystemFont(ofSize: 22, weight: .semibold))
        /// Numbers in tables and lists.
        public var digits: UIFont = UIFontMetrics(forTextStyle: .callout)
            .scaledFont(for: .monospacedDigitSystemFont(ofSize: 16, weight: .regular))
        public var code: UIFont = UIFontMetrics(forTextStyle: .callout)
            .scaledFont(for: .monospacedSystemFont(ofSize: 15, weight: .regular))

        public init() {}
    }

    // MARK: - Spacing, radius, sizes

    public struct Spacing {
        public var xxs: CGFloat = 2
        public var xs: CGFloat = 4
        public var s: CGFloat = 8
        public var m: CGFloat = 12
        public var l: CGFloat = 16
        public var xl: CGFloat = 24
        /// Left and right margin of the chat.
        public var screenInset: CGFloat = 16
        /// Space between rows of the chat.
        public var rowGap: CGFloat = 4
        /// Padding inside cards.
        public var cardPadding: CGFloat = 14
        /// Padding inside message bubbles.
        public var bubblePadding = UIEdgeInsets(top: 9, left: 14, bottom: 9, right: 14)

        public init() {}
    }

    public struct Radius {
        public var small: CGFloat = 8
        public var medium: CGFloat = 12
        public var card: CGFloat = 18
        public var bubble: CGFloat = 20
        public var button: CGFloat = 12

        public init() {}
    }

    public struct Sizes {
        public var sendButton: CGFloat = 34
        public var chartHeight: CGFloat = 200
        /// The icon tile in card headers.
        public var iconTile: CGFloat = 32
        public var typingDot: CGFloat = 8
        /// Buttons in cards.
        public var buttonHeight: CGFloat = 44
        /// The far side of a bubble keeps this share of the width free, so bubbles read as left or right.
        public var bubbleMaxWidth: CGFloat = 0.8
        /// Widest table column before text wraps.
        public var maxColumnWidth: CGFloat = 220
        /// Lines the composer grows to before it scrolls.
        public var composerMaxLines: Int = 6

        public init() {}
    }

    // MARK: - Icons

    /// SF Symbol names, or asset names in the main bundle (an asset with the name wins).
    public struct Icons {
        public var send = "arrow.up.circle.fill"
        public var stop = "stop.circle.fill"
        public var activity = "sparkle.magnifyingglass"
        public var approval = "wand.and.stars"
        public var check = "checkmark"
        public var checkFilled = "checkmark.circle.fill"
        public var radioOff = "circle"
        public var checkboxOn = "checkmark.square.fill"
        public var checkboxOff = "square"
        public var rejected = "xmark.circle"
        public var failed = "exclamationmark.circle.fill"
        public var warning = "exclamationmark.triangle.fill"
        public var info = "info.circle.fill"
        public var success = "checkmark.seal.fill"
        public var error = "xmark.octagon.fill"
        public var other = "pencil"
        public var deltaUp = "arrow.up.right"
        public var deltaDown = "arrow.down.right"
        public var star = "star"
        public var starFilled = "star.fill"
        public var thumbsUp = "hand.thumbsup"
        public var thumbsDown = "hand.thumbsdown"
        public var faces = ["face.dashed", "cloud.rain", "cloud", "cloud.sun", "sun.max"]
        public var chevron = "chevron.right"
        public var copy = "doc.on.doc"

        public init() {}

        public func image(_ name: String, font: UIFont? = nil) -> UIImage? {
            if let asset = UIImage(named: name) { return asset }
            guard let font else { return UIImage(systemName: name) }
            return UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(font: font))
        }

        public func tone(_ tone: NoticeBlock.Tone) -> String {
            switch tone {
            case .info: return info
            case .success: return success
            case .warning: return warning
            case .error: return error
            }
        }
    }

    // MARK: - Texts

    public struct Strings {
        public var placeholder = "Message"
        public var send = "Send"
        public var stop = "Stop"
        public var submit = "Send"
        public var approve = "Approve"
        public var reject = "Reject"
        public var cancel = "Cancel"
        public var other = "Other…"
        public var otherTitle = "Your answer"
        public var statusPending = "Waiting for you"
        public var statusApplied = "Applied"
        public var statusRejected = "Rejected"
        public var statusFailed = "Failed"
        public var highRisk = "This change is hard to undo. Approving asks you to type a confirmation."
        public var confirmTitle = "Approve this change?"
        /// `%@` is the phrase.
        public var confirmMessage = "Type “%@” to approve."
        public var hiddenValue = "••••"
        public var you = "You"
        public var assistant = "Assistant"
        public var typing = "Assistant is typing"
        public var required = "Required"
        public var copy = "Copy"
        public var showAll: (Int) -> String = { "Show all \($0) changes" }
        public var more: (Int) -> String = { "\($0) more" }

        public init() {}
    }

    // MARK: - Layout

    public struct Layout {
        public enum AssistantStyle {
            /// Full-width text on the background, like ChatGPT. Good for long answers with tables.
            case plain
            /// A gray bubble on the left, like Messages.
            case bubble
        }

        public enum ComposerStyle {
            /// Liquid Glass on iOS 26 and later, a filled capsule before.
            case glass
            /// A filled rounded field above a separator.
            case filled
        }

        public var assistantStyle: AssistantStyle = .plain
        public var composerStyle: ComposerStyle = .glass
        /// Suggestions show as a horizontal row of capsules above the composer.
        public var showsSuggestions = true
        /// Approvals show their status ("Waiting for you", "Applied") in a capsule next to the title.
        public var showsStatusBadge = true
        /// A long press on a message offers Copy.
        public var allowsCopy = true
        /// A tap on the chat hides the keyboard. The typed text stays.
        public var tapDismissesKeyboard = true

        public init() {}
    }
}

// MARK: - Value formatting

/// Turns block values into text. Replace the closures to use the app's own formatters.
public struct ValueFormatter {
    public var locale: Locale = .current
    public var format: ((ChatValue, Locale) -> String) = ValueFormatter.standard
    /// A change, with a sign: "+€12.00", "−3%".
    public var formatSigned: ((ChatValue, Locale) -> String) = ValueFormatter.standardSigned
    /// Short axis labels for charts: "€1.2K".
    public var formatAxis: ((ChatValue, Locale) -> String) = ValueFormatter.standardAxis

    public init() {}

    public func string(_ value: ChatValue) -> String { format(value, locale) }
    public func signed(_ value: ChatValue) -> String { formatSigned(value, locale) }
    public func axis(_ value: ChatValue) -> String { formatAxis(value, locale) }

    public static func standard(_ value: ChatValue, locale: Locale) -> String {
        switch value {
        case let .text(text):
            return text
        case let .number(number):
            return number.formatted(.number.locale(locale).precision(.fractionLength(0...2)))
        case let .money(minor, currency):
            let digits = minorDigits(currency)
            let amount = Decimal(minor) / pow(10, digits)
            return amount.formatted(.currency(code: currency).locale(locale).precision(.fractionLength(digits)))
        case let .percent(fraction):
            return fraction.formatted(.percent.locale(locale).precision(.fractionLength(0...1)))
        case let .date(text):
            return formatDate(text, locale: locale)
        }
    }

    public static func standardSigned(_ value: ChatValue, locale: Locale) -> String {
        let text = standard(value, locale: locale)
        switch value.sign {
        case 1: return "+" + text
        case -1: return "−" + standard(value.magnitude, locale: locale)
        default: return text
        }
    }

    public static func standardAxis(_ value: ChatValue, locale: Locale) -> String {
        switch value {
        case let .money(minor, currency):
            let amount = Double(minor) / pow(10, Double(minorDigits(currency)))
            // Compact currency notation needs iOS 18, so the symbol goes in front of a compact number.
            let formatter = NumberFormatter()
            formatter.locale = locale
            formatter.numberStyle = .currency
            formatter.currencyCode = currency
            let number = amount.formatted(.number.locale(locale).notation(.compactName).precision(.significantDigits(1...3)))
            return (formatter.currencySymbol ?? currency) + number
        case let .number(number):
            return number.formatted(.number.locale(locale).notation(.compactName).precision(.significantDigits(1...3)))
        default:
            return standard(value, locale: locale)
        }
    }

    static func minorDigits(_ currency: String) -> Int {
        ["JPY", "KRW", "ISK", "CLP", "VND"].contains(currency.uppercased()) ? 0 : 2
    }

    static func formatDate(_ text: String, locale: Locale) -> String {
        if text.count == 10, let date = try? Date(text, strategy: .iso8601.year().month().day().dateSeparator(.dash)) {
            return date.formatted(.dateTime.locale(locale).day().month(.abbreviated).year())
        }
        if let date = try? Date(text, strategy: .iso8601) {
            return date.formatted(.dateTime.locale(locale).day().month(.abbreviated).hour().minute())
        }
        return text
    }
}

extension ChatValue {
    var magnitude: ChatValue {
        switch self {
        case let .number(value): return .number(abs(value))
        case let .percent(value): return .percent(abs(value))
        case let .money(minor, currency): return .money(minor: minor == .min ? .max : abs(minor), currency: currency)
        default: return self
        }
    }
}

extension UIFont {
    var bold: UIFont {
        fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: 0) } ?? self
    }
}
#endif
