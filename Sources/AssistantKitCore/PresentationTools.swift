import Foundation

/// A function tool for a model: its name, description and JSON Schema parameters.
/// Map it to your provider's type, for example ChatGPTLogin's
/// `AIChatTool(name:description:parameters: tool.parameters.foundationObject as! [String: Any])`.
public struct AssistantTool: Equatable, Sendable {
    public var name: String
    public var description: String
    public var parameters: JSONValue

    public init(name: String, description: String, parameters: JSONValue) {
        self.name = name
        self.description = description
        self.parameters = parameters
    }
}

/// Tools that let a model show blocks and ask the user, like an A2UI catalog that the model writes to.
/// The app runs a call with `PresentationTools.run`, shows the result's block and sends `output` back.
///
/// Numbers in `show_kpis`, `show_table` and `show_chart` come from the model. When exact numbers matter, build
/// those blocks in the app from tool results instead (Finance Tracker's server does this) and leave them out.
public enum PresentationTools {
    public enum Name: String, CaseIterable, Sendable {
        case askUser = "ask_user"
        case askForm = "ask_form"
        case askRating = "ask_rating"
        case suggestReplies = "suggest_replies"
        case showNotice = "show_notice"
        case showKPIs = "show_kpis"
        case showTable = "show_table"
        case showChart = "show_chart"
    }

    /// What a presentation call produced.
    public struct Result: Equatable, Sendable {
        /// The block to show, if any.
        public var block: ChatBlock?
        /// Suggested replies to show above the composer.
        public var replies: [String]
        /// The tool output to send back to the model.
        public var output: String
        /// True for questions: the model should end its turn, and the user's answer is the next message.
        public var endsTurn: Bool
    }

    public enum Failure: Error, Equatable, LocalizedError {
        case unknownTool(String)
        case invalidArguments(String)

        public var errorDescription: String? {
            switch self {
            case let .unknownTool(name): return "Unknown presentation tool \(name)."
            case let .invalidArguments(message): return message
            }
        }

        /// The error as tool output, so the model can correct its call.
        public var output: String { #"{"error":"\#(errorDescription ?? "")"}"# }
    }

    /// The tool definitions. Pass the names you want; the default is the asking tools and suggest_replies.
    public static func tools(_ names: [Name] = [.askUser, .askForm, .askRating, .suggestReplies, .showNotice]) -> [AssistantTool] {
        names.map(definition)
    }

    public static func handles(_ toolName: String) -> Bool { Name(rawValue: toolName) != nil }

    /// Runs a presentation call: decodes its JSON arguments into a block.
    public static func run(name: String, arguments: String) throws -> Result {
        guard let tool = Name(rawValue: name) else { throw Failure.unknownTool(name) }
        let data = Data(arguments.utf8)
        let decoder = ChatBlock.decoder
        do {
            switch tool {
            case .askUser:
                let block = try decoder.decode(ChoicesBlock.self, from: data)
                guard block.options.count >= 2 else { throw Failure.invalidArguments("Give at least two options.") }
                return Result(block: .choices(block), replies: [], output: askedOutput, endsTurn: true)
            case .askForm:
                let block = try decoder.decode(FormBlock.self, from: data)
                guard !block.fields.isEmpty else { throw Failure.invalidArguments("Give at least one field.") }
                return Result(block: .form(block), replies: [], output: askedOutput, endsTurn: true)
            case .askRating:
                return Result(block: .rating(try decoder.decode(RatingBlock.self, from: data)), replies: [], output: askedOutput, endsTurn: true)
            case .suggestReplies:
                struct Arguments: Decodable { var replies: [String] }
                let replies = try decoder.decode(Arguments.self, from: data).replies
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(4)
                return Result(block: nil, replies: Array(replies), output: shownOutput, endsTurn: false)
            case .showNotice:
                return Result(block: .notice(try decoder.decode(NoticeBlock.self, from: data)), replies: [], output: shownOutput, endsTurn: false)
            case .showKPIs:
                return Result(block: .kpis(try decoder.decode(KPIBlock.self, from: data)), replies: [], output: shownOutput, endsTurn: false)
            case .showTable:
                struct Arguments: Decodable {
                    var title: String?
                    var columns: [TableBlock.Column]
                    var rows: [[ChatValue]]
                }
                let arguments = try decoder.decode(Arguments.self, from: data)
                let rows = arguments.rows.map { cells in
                    Dictionary(zip(arguments.columns.map(\.key), cells), uniquingKeysWith: { first, _ in first })
                }
                return Result(block: .table(TableBlock(title: arguments.title, columns: arguments.columns, rows: rows)),
                              replies: [], output: shownOutput, endsTurn: false)
            case .showChart:
                return Result(block: .chart(try decoder.decode(ChartBlock.self, from: data)), replies: [], output: shownOutput, endsTurn: false)
            }
        } catch let failure as Failure {
            throw failure
        } catch {
            throw Failure.invalidArguments("The arguments do not match the schema: \(error)")
        }
    }

    static let shownOutput = #"{"shown":true}"#
    static let askedOutput = #"{"shown":true,"note":"End your turn now. The user's answer arrives as their next message."}"#

    // MARK: - Definitions

    private static func definition(_ name: Name) -> AssistantTool {
        switch name {
        case .askUser:
            return AssistantTool(
                name: name.rawValue,
                description: "Ask the user one question with 2 to 6 answers as buttons, when you need a choice before you go on. " +
                    "Ends your turn: the answer arrives as the user's next message.",
                parameters: object([
                    "question": string("The question, one sentence."),
                    "options": array(of: object([
                        "label": string("The button text, short."),
                        "value": string("The reply sent when chosen, if it differs from the label."),
                        "detail": string("An optional second line that explains the option."),
                    ], required: ["label"]), min: 2, max: 6),
                    "multiple": boolean("Let the user pick several answers."),
                    "style": enumeration("list: full rows (default), good with details. chips: compact, for short answers.", ["list", "chips"]),
                    "allows_other": boolean("Add an 'Other' answer the user types."),
                ], required: ["question", "options"]))
        case .askForm:
            return AssistantTool(
                name: name.rawValue,
                description: "Ask the user for a few values at once (1 to 6 fields), for example bodyweight and goal. " +
                    "Ends your turn: the values arrive as the user's next message.",
                parameters: object([
                    "title": string("A short title."),
                    "message": string("Why you ask, one sentence."),
                    "fields": array(of: object([
                        "id": string("A key for the value."),
                        "label": string("The field label."),
                        "kind": enumeration("The input.", ["text", "number", "toggle", "choice", "stepper", "date"]),
                        "placeholder": string("Hint text for text and number fields."),
                        "options": array(of: string("An answer."), min: 2, max: 8),
                        "min": number("Smallest number."),
                        "max": number("Largest number."),
                        "step": number("Step for a stepper."),
                        "unit": string("Unit after the number, for example kg."),
                        "is_required": boolean("The user must fill it in."),
                    ], required: ["id", "label", "kind"]), min: 1, max: 6),
                    "submit_title": string("The button text, default Send."),
                ], required: ["fields"]))
        case .askRating:
            return AssistantTool(
                name: name.rawValue,
                description: "Ask the user to rate something on a scale, for example how hard a workout felt. " +
                    "Ends your turn: the rating arrives as the user's next message.",
                parameters: object([
                    "question": string("The question, one sentence."),
                    "scale": enumeration("thumbs (up or down), stars (1 to 5), faces (1 to 5), ten (1 to 10).", ["thumbs", "stars", "faces", "ten"]),
                    "low_label": string("Word under the low end, for example Too easy."),
                    "high_label": string("Word under the high end, for example Too hard."),
                ], required: ["question", "scale"]))
        case .suggestReplies:
            return AssistantTool(
                name: name.rawValue,
                description: "Offer up to 4 short follow-up messages the user can send with one tap. Call it at the end of most answers.",
                parameters: object([
                    "replies": array(of: string("A message in the user's voice, under 60 characters."), min: 1, max: 4),
                ], required: ["replies"]))
        case .showNotice:
            return AssistantTool(
                name: name.rawValue,
                description: "Show a short highlighted note: a tip, a success, a warning or an error. Use it for one thing the user must not miss.",
                parameters: object([
                    "tone": enumeration("The kind of note.", ["info", "success", "warning", "error"]),
                    "title": string("A few words."),
                    "text": string("One or two sentences."),
                ], required: ["tone", "text"]))
        case .showKPIs:
            return AssistantTool(
                name: name.rawValue,
                description: "Show 1 to 6 key numbers as tiles. Use only numbers from tool results.",
                parameters: object([
                    "title": string("A short title."),
                    "tiles": array(of: object([
                        "label": string("What the number is."),
                        "value": valueSchema,
                        "delta": valueSchema,
                        "good": enumeration("Which way of delta is good.", ["up", "down"]),
                        "caption": string("Text after the change, for example vs last month."),
                    ], required: ["label", "value"]), min: 1, max: 6),
                ], required: ["tiles"]))
        case .showTable:
            return AssistantTool(
                name: name.rawValue,
                description: "Show a table. Use only numbers from tool results.",
                parameters: object([
                    "title": string("A short title."),
                    "columns": array(of: object([
                        "key": string("A key for the column."),
                        "label": string("The header."),
                        "kind": enumeration("How values show.", ["text", "number", "money", "percent", "date"]),
                    ], required: ["key", "label"]), min: 1, max: 6),
                    "rows": array(of: array(of: valueSchema, min: 1, max: 6), min: 1, max: 50),
                ], required: ["columns", "rows"]))
        case .showChart:
            return AssistantTool(
                name: name.rawValue,
                description: "Show a bar, line or donut chart. Use only numbers from tool results.",
                parameters: object([
                    "title": string("A short title."),
                    "kind": enumeration("The chart.", ["bar", "line", "donut"]),
                    "labels": array(of: string("A label on the x axis, or a slice."), min: 1, max: 24),
                    "series": array(of: object([
                        "name": string("The series name."),
                        "values": array(of: number("One value per label."), min: 1, max: 24),
                    ], required: ["name", "values"]), min: 1, max: 4),
                    "value_kind": enumeration("How values show.", ["number", "money", "percent"]),
                    "currency": string("ISO currency code for money, for example EUR."),
                ], required: ["kind", "labels", "series"]))
        }
    }

    /// A value: a string, a number, or money in minor units.
    private static let valueSchema: JSONValue = [
        "description": "A number, a text, or money as {\"kind\":\"money\",\"minor\":cents,\"currency\":\"EUR\"}.",
        "anyOf": [
            ["type": "number"],
            ["type": "string"],
            object(["kind": enumeration("", ["money", "percent", "date"]), "minor": ["type": "integer"],
                    "currency": ["type": "string"], "value": [:]], required: ["kind"]),
        ],
    ]

    private static func object(_ properties: [String: JSONValue], required: [String] = []) -> JSONValue {
        ["type": "object", "properties": .object(properties), "required": .array(required.map(JSONValue.string)),
         "additionalProperties": false]
    }

    private static func string(_ description: String) -> JSONValue { ["type": "string", "description": .string(description)] }
    private static func number(_ description: String) -> JSONValue { ["type": "number", "description": .string(description)] }
    private static func boolean(_ description: String) -> JSONValue { ["type": "boolean", "description": .string(description)] }

    private static func enumeration(_ description: String, _ values: [String]) -> JSONValue {
        ["type": "string", "description": .string(description), "enum": .array(values.map(JSONValue.string))]
    }

    private static func array(of items: JSONValue, min: Int, max: Int) -> JSONValue {
        ["type": "array", "items": items, "minItems": .number(Double(min)), "maxItems": .number(Double(max))]
    }
}
