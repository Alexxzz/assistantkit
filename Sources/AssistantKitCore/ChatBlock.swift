import Foundation

/// A rich component in the chat: something the assistant shows the user, or asks them.
///
/// Like an A2UI catalog, each block has a `type` and fixed fields with a meaning (a KPI, a table, a question).
/// The app draws it with its own theme; the block carries no colors or fonts. Blocks the library does not know
/// decode as `.custom`, and the app can register a renderer for them.
///
/// JSON uses snake_case keys: decode with `ChatBlock.decoder` and encode with `ChatBlock.encoder`.
public enum ChatBlock: Codable, Equatable, Sendable {
    case markdown(MarkdownBlock)
    case kpis(KPIBlock)
    case table(TableBlock)
    case chart(ChartBlock)
    case notice(NoticeBlock)
    case offer(OfferBlock)
    case choices(ChoicesBlock)
    case form(FormBlock)
    case rating(RatingBlock)
    case approval(ApprovalBlock)
    case custom(CustomBlock)

    public var type: String {
        switch self {
        case .markdown: return "markdown"
        case .kpis: return "kpis"
        case .table: return "table"
        case .chart: return "chart"
        case .notice: return "notice"
        case .offer: return "offer"
        case .choices: return "choices"
        case .form: return "form"
        case .rating: return "rating"
        case .approval: return "approval"
        case let .custom(block): return block.type
        }
    }

    /// Blocks that wait for an answer from the user.
    public var asksUser: Bool {
        switch self {
        case .choices, .form, .rating, .approval: return true
        default: return false
        }
    }

    private enum TypeKey: String, CodingKey { case type }

    public init(from decoder: Decoder) throws {
        let type = try decoder.container(keyedBy: TypeKey.self).decode(String.self, forKey: .type)
        switch type {
        case "markdown": self = .markdown(try MarkdownBlock(from: decoder))
        case "kpis": self = .kpis(try KPIBlock(from: decoder))
        case "table": self = .table(try TableBlock(from: decoder))
        case "chart": self = .chart(try ChartBlock(from: decoder))
        case "notice": self = .notice(try NoticeBlock(from: decoder))
        case "offer": self = .offer(try OfferBlock(from: decoder))
        case "choices": self = .choices(try ChoicesBlock(from: decoder))
        case "form": self = .form(try FormBlock(from: decoder))
        case "rating": self = .rating(try RatingBlock(from: decoder))
        case "approval": self = .approval(try ApprovalBlock(from: decoder))
        default: self = .custom(CustomBlock(type: type, data: try JSONValue(from: decoder)))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: TypeKey.self)
        try container.encode(type, forKey: .type)
        switch self {
        case let .markdown(block): try block.encode(to: encoder)
        case let .kpis(block): try block.encode(to: encoder)
        case let .table(block): try block.encode(to: encoder)
        case let .chart(block): try block.encode(to: encoder)
        case let .notice(block): try block.encode(to: encoder)
        case let .offer(block): try block.encode(to: encoder)
        case let .choices(block): try block.encode(to: encoder)
        case let .form(block): try block.encode(to: encoder)
        case let .rating(block): try block.encode(to: encoder)
        case let .approval(block): try block.encode(to: encoder)
        case let .custom(block):
            if case let .object(fields) = block.data {
                var dynamic = encoder.container(keyedBy: DynamicKey.self)
                for (key, value) in fields where key != "type" { try dynamic.encode(value, forKey: DynamicKey(key)) }
            }
        }
    }

    public static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    public static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }
}

struct DynamicKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}

// MARK: - Showing information

/// Markdown text in a card, for example a summary the app writes itself.
public struct MarkdownBlock: Codable, Equatable, Sendable {
    public var title: String?
    public var text: String

    public init(title: String? = nil, text: String) {
        self.title = title
        self.text = text
    }
}

/// Key numbers as tiles in a grid.
public struct KPIBlock: Codable, Equatable, Sendable {
    public struct Tile: Codable, Equatable, Sendable {
        public enum Direction: String, Codable, Sendable { case up, down }

        public var label: String
        public var value: ChatValue
        /// The change against a period before. Its color says whether it goes the good way.
        public var delta: ChatValue?
        /// Which way of `delta` is good. Nil shows the change without a color.
        public var good: Direction?
        /// Text after the change, for example "vs November".
        public var caption: String?
        /// Hidden while the app's privacy mode is on.
        public var isPrivate: Bool?

        public init(label: String, value: ChatValue, delta: ChatValue? = nil, good: Direction? = nil,
                    caption: String? = nil, isPrivate: Bool? = nil) {
            self.label = label
            self.value = value
            self.delta = delta
            self.good = good
            self.caption = caption
            self.isPrivate = isPrivate
        }

        /// True when the change goes the good way, false when the bad way, nil when it is unknown or zero.
        public var isGood: Bool? {
            guard let delta, let good, delta.sign != 0 else { return nil }
            return (delta.sign > 0) == (good == .up)
        }
    }

    public var title: String?
    public var tiles: [Tile]
    /// A line under the block, for example where the numbers come from.
    public var footer: String?

    public init(title: String? = nil, tiles: [Tile], footer: String? = nil) {
        self.title = title
        self.tiles = tiles
        self.footer = footer
    }
}

/// A table. Numeric columns line up on the right in tabular digits.
public struct TableBlock: Codable, Equatable, Sendable {
    public struct Column: Codable, Equatable, Sendable {
        public var key: String
        public var label: String
        public var kind: ChatValueKind?
        public var isPrivate: Bool?

        public init(key: String, label: String, kind: ChatValueKind? = nil, isPrivate: Bool? = nil) {
            self.key = key
            self.label = label
            self.kind = kind
            self.isPrivate = isPrivate
        }
    }

    public var title: String?
    public var columns: [Column]
    /// Cells by column key.
    public var rows: [[String: ChatValue]]
    public var footer: String?

    public init(title: String? = nil, columns: [Column], rows: [[String: ChatValue]], footer: String? = nil) {
        self.title = title
        self.columns = columns
        self.rows = rows
        self.footer = footer
    }

    /// Builds a table from raw JSON rows, as a server sends them: each cell is read by its column's kind.
    public init(title: String? = nil, columns: [Column], jsonRows: [[String: JSONValue]], currency: String = "EUR",
                percentIsWhole: Bool = false, footer: String? = nil) {
        self.init(title: title, columns: columns, rows: jsonRows.map { row in
            var cells: [String: ChatValue] = [:]
            for column in columns {
                if let value = (column.kind ?? .text).value(from: row[column.key], currency: currency, percentIsWhole: percentIsWhole) {
                    cells[column.key] = value
                }
            }
            return cells
        }, footer: footer)
    }
}

/// A bar, line or donut chart.
public struct ChartBlock: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case bar, line, donut }

    public struct Series: Codable, Equatable, Sendable {
        public var name: String
        /// One value per label. Money is in minor units.
        public var values: [Double]

        public init(name: String, values: [Double]) {
            self.name = name
            self.values = values
        }
    }

    public var title: String?
    public var kind: Kind
    public var labels: [String]
    public var series: [Series]
    public var valueKind: ChatValueKind?
    public var currency: String?
    public var isPrivate: Bool?
    public var footer: String?

    public init(title: String? = nil, kind: Kind, labels: [String], series: [Series], valueKind: ChatValueKind? = nil,
                currency: String? = nil, isPrivate: Bool? = nil, footer: String? = nil) {
        self.title = title
        self.kind = kind
        self.labels = labels
        self.series = series
        self.valueKind = valueKind
        self.currency = currency
        self.isPrivate = isPrivate
        self.footer = footer
    }

    public func value(_ number: Double) -> ChatValue {
        switch valueKind ?? .number {
        case .money: return .money(minor: Int64(number.rounded()), currency: currency ?? "EUR")
        case .percent: return .percent(number)
        default: return .number(number)
        }
    }
}

/// A short message with a tone: a tip, a success, a warning or an error.
public struct NoticeBlock: Codable, Equatable, Sendable {
    public enum Tone: String, Codable, Sendable { case info, success, warning, error }

    public var tone: Tone
    public var title: String?
    public var text: String
    /// An optional button. Tapping it sends `ChatAction.blockAction(name: "notice")`.
    public var actionTitle: String?

    public init(tone: Tone = .info, title: String? = nil, text: String, actionTitle: String? = nil) {
        self.tone = tone
        self.title = title
        self.text = text
        self.actionTitle = actionTitle
    }
}

/// A card that leads somewhere: a short preview of items and one button, for example "Start review".
public struct OfferBlock: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var title: String
        public var detail: String?
        public var value: ChatValue?
        public var isPrivate: Bool?

        public init(title: String, detail: String? = nil, value: ChatValue? = nil, isPrivate: Bool? = nil) {
            self.title = title
            self.detail = detail
            self.value = value
            self.isPrivate = isPrivate
        }
    }

    public var title: String?
    public var message: String?
    /// An SF Symbol or an asset name for the header tile.
    public var icon: String?
    public var items: [Item]
    /// Items not in the preview, shown as "N more".
    public var moreCount: Int?
    public var buttonTitle: String

    public init(title: String? = nil, message: String? = nil, icon: String? = nil, items: [Item] = [], moreCount: Int? = nil,
                buttonTitle: String) {
        self.title = title
        self.message = message
        self.icon = icon
        self.items = items
        self.moreCount = moreCount
        self.buttonTitle = buttonTitle
    }
}

// MARK: - Asking the user

/// A question with answer buttons. One answer sends at once; several answers need a Send tap.
public struct ChoicesBlock: Codable, Equatable, Sendable {
    public enum Style: String, Codable, Sendable {
        /// Full-width rows with an optional detail line. The default.
        case list
        /// Compact capsules that wrap, for short answers.
        case chips
    }

    public struct Option: Codable, Equatable, Sendable {
        public var label: String
        /// The reply sent when chosen, when it differs from the label.
        public var value: String?
        public var detail: String?
        /// An SF Symbol or an asset name.
        public var icon: String?

        public init(label: String, value: String? = nil, detail: String? = nil, icon: String? = nil) {
            self.label = label
            self.value = value
            self.detail = detail
            self.icon = icon
        }

        public var reply: String { value.flatMap { $0.isEmpty ? nil : $0 } ?? label }
    }

    public var question: String
    public var options: [Option]
    public var multiple: Bool?
    public var style: Style?
    /// Adds an "Other" answer that the user types.
    public var allowsOther: Bool?

    public init(question: String, options: [Option], multiple: Bool? = nil, style: Style? = nil, allowsOther: Bool? = nil) {
        self.question = question
        self.options = options
        self.multiple = multiple
        self.style = style
        self.allowsOther = allowsOther
    }
}

/// A few fields the user fills in, for example their bodyweight and goal.
public struct FormBlock: Codable, Equatable, Sendable {
    public struct Field: Codable, Equatable, Sendable {
        public enum Kind: String, Codable, Sendable { case text, number, toggle, choice, stepper, date }

        public var id: String
        public var label: String
        public var kind: Kind
        public var placeholder: String?
        /// The starting value: a string, number or bool.
        public var value: JSONValue?
        /// Answers for `choice`.
        public var options: [String]?
        public var min: Double?
        public var max: Double?
        public var step: Double?
        /// Shown after a number, for example "kg".
        public var unit: String?
        public var isRequired: Bool?

        public init(id: String, label: String, kind: Kind, placeholder: String? = nil, value: JSONValue? = nil,
                    options: [String]? = nil, min: Double? = nil, max: Double? = nil, step: Double? = nil,
                    unit: String? = nil, isRequired: Bool? = nil) {
            self.id = id
            self.label = label
            self.kind = kind
            self.placeholder = placeholder
            self.value = value
            self.options = options
            self.min = min
            self.max = max
            self.step = step
            self.unit = unit
            self.isRequired = isRequired
        }
    }

    public var title: String?
    public var message: String?
    public var fields: [Field]
    public var submitTitle: String?

    public init(title: String? = nil, message: String? = nil, fields: [Field], submitTitle: String? = nil) {
        self.title = title
        self.message = message
        self.fields = fields
        self.submitTitle = submitTitle
    }
}

/// "How did that go?" with thumbs, stars or a numbered scale.
public struct RatingBlock: Codable, Equatable, Sendable {
    public enum Scale: String, Codable, Sendable {
        /// Thumbs down (1) and up (2).
        case thumbs
        /// One to five stars.
        case stars
        /// One to ten.
        case ten
        /// Faces from 1 (bad) to 5 (great).
        case faces

        public var range: ClosedRange<Int> {
            switch self {
            case .thumbs: return 1...2
            case .stars, .faces: return 1...5
            case .ten: return 1...10
            }
        }
    }

    public var question: String
    public var scale: Scale
    /// Words under the ends of the scale, for example "Too easy" and "Too hard".
    public var lowLabel: String?
    public var highLabel: String?

    public init(question: String, scale: Scale = .stars, lowLabel: String? = nil, highLabel: String? = nil) {
        self.question = question
        self.scale = scale
        self.lowLabel = lowLabel
        self.highLabel = highLabel
    }
}

/// A change the assistant proposes. Nothing changes until the user approves it.
/// It shows bullet details, or rows before → after (added rows green with +, removed rows struck through).
public struct ApprovalBlock: Codable, Equatable, Sendable {
    public enum Status: String, Codable, Sendable { case pending, applied, rejected, failed }
    public enum Risk: String, Codable, Sendable { case low, high }

    public struct Row: Codable, Equatable, Sendable {
        public enum Kind: String, Codable, Sendable { case changed, added, removed, info }

        public var kind: Kind
        public var title: String
        public var before: String?
        public var after: String?

        public init(kind: Kind, title: String, before: String? = nil, after: String? = nil) {
            self.kind = kind
            self.title = title
            self.before = before
            self.after = after
        }
    }

    public struct Group: Codable, Equatable, Sendable {
        public var title: String?
        public var rows: [Row]

        public init(title: String? = nil, rows: [Row]) {
            self.title = title
            self.rows = rows
        }
    }

    public var title: String
    /// What it affects, for example "Upper / Lower · Mon, Wed, Fri".
    public var subtitle: String?
    /// An SF Symbol or an asset name for the header tile.
    public var icon: String?
    public var summary: String?
    public var details: [String]?
    public var groups: [Group]?
    public var risk: Risk?
    public var status: Status
    /// The line under a decided card, for example "Applied 14:02" or why it failed.
    public var statusText: String?
    /// The user types this phrase to approve a high-risk change.
    public var confirmationPhrase: String?
    public var approveTitle: String?
    public var rejectTitle: String?

    public init(title: String, subtitle: String? = nil, icon: String? = nil, summary: String? = nil, details: [String]? = nil,
                groups: [Group]? = nil, risk: Risk? = nil, status: Status = .pending, statusText: String? = nil,
                confirmationPhrase: String? = nil, approveTitle: String? = nil, rejectTitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.summary = summary
        self.details = details
        self.groups = groups
        self.risk = risk
        self.status = status
        self.statusText = statusText
        self.confirmationPhrase = confirmationPhrase
        self.approveTitle = approveTitle
        self.rejectTitle = rejectTitle
    }

    public var rowCount: Int { groups?.reduce(0) { $0 + $1.rows.count } ?? 0 }
}

/// A block type the app defines. Register a renderer for `type` in `AssistantChatViewController`.
public struct CustomBlock: Equatable, Sendable {
    public var type: String
    public var data: JSONValue

    public init(type: String, data: JSONValue) {
        self.type = type
        self.data = data
    }
}
