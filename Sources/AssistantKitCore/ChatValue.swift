import Foundation

/// A typed value in a table cell, KPI tile or list row. The app formats it with its theme's formatter, so a
/// model or server sends exact numbers and never a preformatted money string.
///
/// JSON: a plain string is `text`, a plain number is `number`, and an object names its kind:
/// `{"kind": "money", "minor": 123456, "currency": "EUR"}`, `{"kind": "percent", "value": 0.12}`,
/// `{"kind": "date", "value": "2026-12-01"}`.
public enum ChatValue: Codable, Equatable, Hashable, Sendable {
    case text(String)
    case number(Double)
    /// Money in minor units (cents), so no floating point touches it.
    case money(minor: Int64, currency: String)
    /// A fraction: 0.12 shows as 12%.
    case percent(Double)
    /// `YYYY-MM-DD`, or an ISO 8601 date-time.
    case date(String)

    private enum CodingKeys: String, CodingKey { case kind, value, minor, currency }

    public init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer() {
            if let text = try? single.decode(String.self) { self = .text(text); return }
            if let number = try? single.decode(Double.self) { self = .number(number); return }
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(String.self, forKey: .kind)
        switch kind {
        case "money":
            self = .money(minor: try container.decode(Int64.self, forKey: .minor),
                          currency: try container.decodeIfPresent(String.self, forKey: .currency) ?? "EUR")
        case "percent": self = .percent(try container.decode(Double.self, forKey: .value))
        case "date": self = .date(try container.decode(String.self, forKey: .value))
        case "number": self = .number(try container.decode(Double.self, forKey: .value))
        default: self = .text(try container.decodeIfPresent(String.self, forKey: .value) ?? "")
        }
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case let .text(text):
            var single = encoder.singleValueContainer()
            try single.encode(text)
        case let .number(number):
            var single = encoder.singleValueContainer()
            try single.encode(number)
        case let .money(minor, currency):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode("money", forKey: .kind)
            try container.encode(minor, forKey: .minor)
            try container.encode(currency, forKey: .currency)
        case let .percent(value):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode("percent", forKey: .kind)
            try container.encode(value, forKey: .value)
        case let .date(value):
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode("date", forKey: .kind)
            try container.encode(value, forKey: .value)
        }
    }

    /// Numbers, money and percentages line up on the right in tables.
    public var isNumeric: Bool {
        switch self {
        case .number, .money, .percent: return true
        case .text, .date: return false
        }
    }

    /// The sign of a numeric value, for "good" and "bad" colors on a change.
    public var sign: Int {
        switch self {
        case let .number(value), let .percent(value): return value > 0 ? 1 : value < 0 ? -1 : 0
        case let .money(minor, _): return minor > 0 ? 1 : minor < 0 ? -1 : 0
        case .text, .date: return 0
        }
    }
}

/// How the values of a table column or a chart are shown. A cell value of another kind is shown as it is.
public enum ChatValueKind: String, Codable, Equatable, Hashable, Sendable {
    case text, number, money, percent, date

    /// Reads a raw JSON cell (as a server sends it) as a value of this kind.
    /// Money cells are minor units; percent cells are fractions, unless `percentIsWhole` (12 = 12%).
    public func value(from json: JSONValue?, currency: String = "EUR", percentIsWhole: Bool = false) -> ChatValue? {
        guard let json, json != .null else { return nil }
        switch self {
        case .money:
            guard let minor = json.int64Value else { return json.stringValue.map(ChatValue.text) }
            return .money(minor: minor, currency: currency)
        case .percent:
            guard let number = json.doubleValue else { return json.stringValue.map(ChatValue.text) }
            return .percent(percentIsWhole ? number / 100 : number)
        case .number:
            guard let number = json.doubleValue else { return json.stringValue.map(ChatValue.text) }
            return .number(number)
        case .date:
            return json.stringValue.map(ChatValue.date)
        case .text:
            return json.stringValue.map(ChatValue.text)
        }
    }
}
