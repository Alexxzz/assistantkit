# AssistantKit

A Swift package for an AI assistant chat in a UIKit app: messages with Markdown, and rich blocks that show the
user information (KPIs, tables, charts, notices, offers) or ask for their feedback (choices, forms, ratings,
approvals of a proposed change). It is the shared chat of Finance Tracker's consultant and Stronger's coach.

The package draws the chat and reports what the user does. It keeps no history and talks to no model: the
app owns the conversation (a server stream, or a local tool loop with ChatGPTLogin) and renders it.

- `AssistantKitCore`: Foundation only. The block catalog (`ChatBlock`), chat rows (`ChatItem`), user actions
  (`ChatAction`), the Markdown parser and the model tools that make blocks (`PresentationTools`).
- `AssistantKit`: UIKit (iOS 17). `AssistantChatViewController`, the block views and `AssistantTheme`.

System frameworks only (UIKit, SwiftUI for Swift Charts). macOS is in the platforms so that `swift test` runs the
core tests on a Mac.

## Add the package

In Xcode, **File > Add Package Dependencies**, enter `https://github.com/Alexxzz/assistantkit`, and add
`AssistantKit` to the app target. In a `Package.swift`:
`.package(url: "https://github.com/Alexxzz/assistantkit", from: "0.1.0")`.

## Usage

```swift
import AssistantKit   // also brings AssistantKitCore: blocks, actions, Markdown

let chat = AssistantChatViewController(theme: theme)
chat.onAction = { [weak presenter] action in presenter?.handle(action) }

chat.render(AssistantChatState(
    items: [
        ChatItem(id: "m1", .user("How did November go?")),
        ChatItem(id: "m2", .activity("Checked totals")),
        ChatItem(id: "m3", .block(.kpis(kpis))),
        ChatItem(id: "draft", .assistant(streamedText, isStreaming: true)),
    ],
    suggestions: ["Show it per month"],
    isStreaming: true
))
```

Call `render` on every change. Rows are matched by `id`: a row with the same id and new content is updated in
place (a streaming answer does not flicker), and the chat stays at the bottom unless the user scrolled up to read.

### Rows

| `ChatItem.Content` | Shows |
|---|---|
| `.user(text)` | The user's bubble on the right |
| `.assistant(markdown, isStreaming:)` | The answer: full-width text, or a bubble (`layout.assistantStyle`) |
| `.activity(text)` | A small line about what the assistant read |
| `.block(block, state)` | A rich block (below) |
| `.typing` | Three pulsing dots |
| `.working(text)` | A spinner and a line, for example "Checking totals" |
| `.error(text, actionTitle:)` | An error, with an optional button ("Retry", "Manage usage") |
| `.time(text)` | A centered time above a run of messages |

### Blocks

| `ChatBlock` | For | Sends |
|---|---|---|
| `.markdown` | Text in a card | `.link` |
| `.kpis` | Key numbers as tiles, with a change in green or red | |
| `.table` | A table, numbers right-aligned | |
| `.chart` | Bar, line or donut (Swift Charts) | |
| `.notice` | A tip, success, warning or error | `.open` |
| `.offer` | A preview of items and one button ("Start review") | `.open` |
| `.choices` | A question with answers: rows or chips, one or several, "Other" | `.choose` |
| `.form` | Text, number, toggle, choice, stepper and date fields | `.submitForm` |
| `.rating` | Thumbs, stars, faces or 1–10 | `.rate` |
| `.approval` | A proposed change: details or rows before → after, Approve / Reject, a typed confirmation for a high-risk change | `.decide`, `.showAll` |
| `.custom` | Any type the app registers | `.custom` |

Values in blocks are typed (`ChatValue`: text, number, money in minor units, percent, date), so a model or a
server sends exact numbers and the app's formatter shows them. Values marked private show as dots while
`AssistantChatState.hidesPrivateValues` is on.

`BlockState` tells a block about its interaction: `isEnabled` (false once answered or out of date), `isBusy`
(a spinner on the button), `answer` (what the user chose, shown highlighted) and `rowLimit` (approval rows
before "Show all"). Input the user is still making (multiple-choice picks, form values) stays in the chat
screen until they send it.

`ChatAction.replyText(for:)` turns an answer into a user message, for apps that send answers to the model as
the next message.

### Custom blocks

```swift
chat.registerBlock(type: "workout_summary") { block, context in
    WorkoutSummaryView(data: block.data, theme: context.theme) { context.send("open_workout") }
}
```

### A block outside the chat

`AssistantBlockView` draws one block anywhere, with the same look and actions as in the chat. For example, every
row of a long approval in a sheet after "Show all":

```swift
let card = AssistantBlockView(block: .approval(approval), itemId: "p12", theme: theme, presenter: self) { action in
    if case let .decide(_, approve, _) = action { approve ? presenter.apply() : presenter.discard() }
}
```

## Theme

`AssistantTheme` holds every visual value; the defaults follow the system (dynamic colors, Dynamic Type, the
app's tint color). Set only what your app needs:

```swift
var theme = AssistantTheme()
theme.colors.accent = Theme.colors.accent
theme.colors.surface = Theme.colors.surface
theme.fonts.body = Theme.fonts.body
theme.spacing.screenInset = Theme.spacing.screenInset
theme.radius.card = Theme.radius.large
theme.layout.assistantStyle = .bubble     // .plain (full width) or .bubble
theme.layout.composerStyle = .glass       // Liquid Glass on iOS 26, or .filled
theme.layout.showsStatusBadge = false     // approvals without the "Waiting for you" capsule
theme.layout.allowsCopy = true            // long press on a message offers Copy
theme.layout.tapDismissesKeyboard = true  // a tap on the chat hides the keyboard
theme.strings.placeholder = "Ask your coach"
theme.formatter.format = { value, _ in Formatters.chatValue(value) }
```

| Part | Holds |
|---|---|
| `colors` | Background, card surfaces, text, accent, bubbles, success / warning / destructive / info, chart series |
| `fonts` | Body, callout, caption, headline, title, KPI value, tabular digits, code |
| `spacing` | The spacing scale, screen inset, row gap, card and bubble padding |
| `radius` | Small, medium, card, bubble, button |
| `sizes` | Send button, chart height, icon tile, button height, bubble width, column width, composer lines |
| `icons` | SF Symbol or asset names for every icon |
| `strings` | Every text the chat shows itself |
| `layout` | Assistant style, composer style, suggestions, status badges, Copy, tap to hide the keyboard |
| `formatter` | How values become text |

`AssistantChatSamples.everything` is a conversation with every row and block: open
`Sources/AssistantKit/Chat/AssistantChatSamples.swift` in Xcode to see it in the preview canvas while you try a
theme.

## Let a model show blocks

`PresentationTools` gives a model function tools that make blocks: `ask_user` (choices), `ask_form`,
`ask_rating`, `suggest_replies`, `show_notice`, and on request `show_kpis`, `show_table` and `show_chart`.

```swift
let tools = PresentationTools.tools().map {
    AIChatTool(name: $0.name, description: $0.description, parameters: $0.parameters.foundationObject as! [String: Any])
}
// When the model calls one:
if PresentationTools.handles(call.name) {
    do {
        let result = try PresentationTools.run(name: call.name, arguments: call.arguments)
        // Show result.block and result.replies; send result.output back as the tool output.
        // result.endsTurn: a question; stop the loop, the answer is the user's next message.
    } catch let failure as PresentationTools.Failure {
        // Send failure.output back so the model can correct the call.
    }
}
```

When exact numbers matter, build KPI, table and chart blocks in the app from tool results instead, as Finance
Tracker's server does, and leave the `show_*` data tools out.

## A2UI

[A2UI](https://github.com/a2ui-project/a2ui) (Apache-2.0, spec v1.0) lets an agent describe a UI as a flat list
of generic components (Row, Column, Text, Button, TextField, ...) with data bindings, and a renderer draws it.
AssistantKit does not use it, but takes some of its ideas:

- Its official Swift renderer is SwiftUI only. Both apps are UIKit.
- A2UI asks the model to compose layouts from layout primitives. The two apps need blocks with a fixed meaning
  (a KPI, an approval with Approve / Reject), and exact numbers from the app, not from the model.
- Taken from A2UI: a catalog of typed blocks with a `type` and a JSON schema the model writes to; stable ids so a
  block updates in place; one action event with the source id and the user's values (`ChatAction`); custom
  types the app registers; and no styling in the protocol: the theme belongs to the app.

An A2UI surface could later become one more block type (`.custom("a2ui")`) with a UIKit renderer, if an
agent needs free-form layouts.

## Tests

```bash
swift test                    # core tests on the Mac
xcodebuild -scheme AssistantKit-Package -destination 'platform=iOS Simulator,name=iPhone 17' \
  -parallel-testing-enabled NO test   # all tests, with the UI gallery
```

The gallery test renders the sample conversation in several themes. Set `TEST_RUNNER_ASSISTANTKIT_GALLERY` to a
folder to keep the PNGs.

## License

MIT. See [LICENSE](LICENSE).
