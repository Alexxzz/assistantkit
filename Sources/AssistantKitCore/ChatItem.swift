import Foundation

/// One row of the chat. The app builds the list from its own history and stream; the chat screen draws it.
/// `id` must be stable: a row with the same id and new content is updated in place, so a streaming answer
/// does not flicker.
public struct ChatItem: Equatable, Identifiable, Sendable {
    public enum Content: Equatable, Sendable {
        /// A message the user sent.
        case user(String)
        /// The assistant's Markdown text. While `isStreaming`, the text grows.
        case assistant(String, isStreaming: Bool = false)
        /// A small line about what the assistant looked at, for example "Read your programs".
        case activity(String)
        /// A rich component and its interaction state.
        case block(ChatBlock, BlockState = BlockState())
        /// Typing dots: the assistant works but has not written anything yet.
        case typing
        /// A spinner with a line, for example "Checking totals".
        case working(String)
        /// An error line, with an optional button (for example "Retry" or "Manage usage").
        /// The button sends `ChatAction.errorAction(id)`.
        case error(String, actionTitle: String? = nil)
        /// A centered time above a run of messages.
        case time(String)
    }

    public var id: String
    public var content: Content

    public init(id: String, _ content: Content) {
        self.id = id
        self.content = content
    }
}

/// What the app tells the chat about a block's interaction. Input that is still being made (picked options
/// of a multiple-choice question, form values) stays inside the chat screen until the user sends it.
public struct BlockState: Equatable, Sendable {
    /// False when the question is answered or out of date, or while a reply runs: its buttons are off.
    public var isEnabled: Bool
    /// A button shows a spinner, for example while an approval is applied.
    public var isBusy: Bool
    /// The answer the user gave, shown as chosen: option replies, a rating as "4", and so on.
    public var answer: [String]
    /// For approvals: a limit on the rows shown in the chat. More rows add "Show all".
    public var rowLimit: Int?

    public init(isEnabled: Bool = true, isBusy: Bool = false, answer: [String] = [], rowLimit: Int? = nil) {
        self.isEnabled = isEnabled
        self.isBusy = isBusy
        self.answer = answer
        self.rowLimit = rowLimit
    }
}

/// Something the user did in the chat. Each interaction with a block names the block's item id, like an
/// A2UI `action` names its source component. `replyText` gives a message to send to the model for it.
public enum ChatAction: Equatable, Sendable {
    case send(String)
    case stop
    /// A suggested reply or a starter was tapped.
    case suggestion(String)
    /// The answers to a choices block. One for a single answer; an "Other" answer is the typed text.
    case choose(itemId: String, values: [String])
    /// The values of a form, by field id.
    case submitForm(itemId: String, values: [String: JSONValue])
    /// A rating from the block's scale.
    case rate(itemId: String, value: Int)
    /// Approve or reject a proposal. `confirmation` is the phrase the user typed, when the block asks for one.
    case decide(itemId: String, approve: Bool, confirmation: String?)
    /// "Show all" on an approval with more rows than the chat shows.
    case showAll(itemId: String)
    /// The button of an offer or a notice.
    case open(itemId: String)
    /// The button on an error row.
    case errorAction(itemId: String)
    /// A link in Markdown text.
    case link(URL)
    /// An action of a custom block.
    case custom(itemId: String, name: String, value: JSONValue)

    /// The user's answer as a chat message, for apps that send answers to the model as the next user message.
    public func replyText(for block: ChatBlock?) -> String? {
        switch self {
        case let .send(text), let .suggestion(text):
            return text
        case let .choose(_, values):
            return values.joined(separator: ", ")
        case let .submitForm(_, values):
            guard case let .form(form)? = block else { return nil }
            return form.fields.compactMap { field in
                guard let value = values[field.id], value != .null else { return nil }
                let text = value.boolValue.map { $0 ? "yes" : "no" } ?? value.stringValue ?? ""
                return "\(field.label): \(text)\(field.unit.map { " \($0)" } ?? "")"
            }.joined(separator: "\n")
        case let .rate(_, value):
            guard case let .rating(rating)? = block else { return "\(value)" }
            switch rating.scale {
            case .thumbs: return value >= 2 ? "👍" : "👎"
            default: return "\(value) / \(rating.scale.range.upperBound)"
            }
        default:
            return nil
        }
    }
}
