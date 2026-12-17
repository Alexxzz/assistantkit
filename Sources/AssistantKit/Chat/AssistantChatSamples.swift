#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// A conversation with every kind of row and block, for Xcode previews and for trying a theme.
public enum AssistantChatSamples {
    public static var everything: AssistantChatState {
        AssistantChatState(items: [
            ChatItem(id: "t1", .time("Today 09:41")),
            ChatItem(id: "u1", .user("How did last month go compared with the month before?")),
            ChatItem(id: "a1", .activity("Checked totals, spending by category")),
            ChatItem(id: "k1", .block(.kpis(KPIBlock(title: "November vs October", tiles: [
                .init(label: "Income", value: .money(minor: 512_000, currency: "EUR"), delta: .money(minor: 12_000, currency: "EUR"), good: .up,
                      caption: "vs Oct", isPrivate: true),
                .init(label: "Spending", value: .money(minor: 348_250, currency: "EUR"), delta: .money(minor: 41_000, currency: "EUR"), good: .down,
                      caption: "vs Oct"),
                .init(label: "Saved", value: .percent(0.32), delta: .percent(-0.05), good: .up),
                .init(label: "Transactions", value: .number(143)),
            ], footer: "get_summary {\"month\":\"2026-11\"}")))),
            ChatItem(id: "m1", .assistant("""
            November cost **€410 more** than October. Most of it is two things:

            - *Travel*: the train tickets for the holiday (€260)
            - Groceries rose a little, as in every December run-up

            | Category | Nov | Oct |
            | --- | ---: | ---: |
            | Groceries | €612 | €540 |
            | Travel | €260 | €0 |
            """)),
            ChatItem(id: "c1", .block(.chart(ChartBlock(title: "Spending per month", kind: .bar, labels: ["Jul", "Aug", "Sep", "Oct", "Nov"],
                                                        series: [.init(name: "Spent", values: [301_000, 288_500, 310_200, 307_250, 348_250])],
                                                        valueKind: .money, currency: "EUR")))),
            ChatItem(id: "d1", .block(.chart(ChartBlock(title: "Where it went", kind: .donut, labels: ["Housing", "Groceries", "Travel", "Other"],
                                                        series: [.init(name: "Nov", values: [95_000, 61_200, 26_000, 40_100])],
                                                        valueKind: .money, currency: "EUR")))),
            ChatItem(id: "tb1", .block(.table(TableBlock(title: "Largest payments", columns: [
                .init(key: "date", label: "Date", kind: .date), .init(key: "name", label: "Payee"), .init(key: "amount", label: "Amount", kind: .money),
            ], rows: [
                ["date": .date("2026-11-03"), "name": .text("NS International"), "amount": .money(minor: -26_000, currency: "EUR")],
                ["date": .date("2026-11-01"), "name": .text("Rent"), "amount": .money(minor: -95_000, currency: "EUR")],
            ])))),
            ChatItem(id: "n1", .block(.notice(NoticeBlock(tone: .warning, title: "Budget almost used", text: "Groceries is at **92%** of its budget with two weeks to go.")))),
            ChatItem(id: "q1", .block(.choices(ChoicesBlock(question: "Which months should I compare?", options: [
                .init(label: "Last 3 months", detail: "September to November"),
                .init(label: "This year", detail: "January to November"),
                .init(label: "Same month last year"),
            ], allowsOther: true)))),
            ChatItem(id: "q2", .block(.choices(ChoicesBlock(question: "Which categories matter most?", options: [
                .init(label: "Groceries"), .init(label: "Travel"), .init(label: "Eating out"), .init(label: "Subscriptions"),
            ], multiple: true, style: .chips)))),
            ChatItem(id: "u2", .user("This year")),
            ChatItem(id: "q3", .block(.choices(ChoicesBlock(question: "Which months should I compare?", options: [
                .init(label: "Last 3 months"), .init(label: "This year"), .init(label: "Same month last year"),
            ], style: .chips)), BlockState(isEnabled: false, answer: ["This year"]))),
            ChatItem(id: "f1", .block(.form(FormBlock(title: "About you", message: "So I can set your starting weights.", fields: [
                .init(id: "weight", label: "Bodyweight", kind: .number, placeholder: "80", unit: "kg", isRequired: true),
                .init(id: "level", label: "Experience", kind: .choice, options: ["New", "1–2 years", "3+ years"]),
                .init(id: "days", label: "Days per week", kind: .stepper, value: 3, min: 2, max: 6, unit: "days"),
                .init(id: "home", label: "I train at home", kind: .toggle),
            ])))),
            ChatItem(id: "r1", .block(.rating(RatingBlock(question: "How hard was today's workout?", scale: .ten, lowLabel: "Too easy", highLabel: "Too hard")))),
            ChatItem(id: "r2", .block(.rating(RatingBlock(question: "Was this answer helpful?", scale: .thumbs)), BlockState(isEnabled: false, answer: ["2"]))),
            ChatItem(id: "p1", .block(.approval(ApprovalBlock(
                title: "Proposed change", subtitle: "Upper / Lower · Mon, Wed, Fri", summary: "Deload week: lighter weights, same reps.",
                groups: [.init(title: "Upper A", rows: [
                    .init(kind: .changed, title: "Bench press", before: "3×8 @ 80 kg", after: "3×8 @ 70 kg"),
                    .init(kind: .added, title: "Face pull", after: "3×15 @ 20 kg"),
                    .init(kind: .removed, title: "Dips", before: "3×10"),
                ]), .init(title: "Lower A", rows: [
                    .init(kind: .changed, title: "Squat", before: "3×5 @ 120 kg", after: "3×5 @ 105 kg"),
                    .init(kind: .changed, title: "Romanian deadlift", before: "3×8 @ 100 kg", after: "3×8 @ 85 kg"),
                ])]
            )), BlockState(rowLimit: 4))),
            ChatItem(id: "p2", .block(.approval(ApprovalBlock(
                title: "Delete rule", subtitle: "Albert Heijn → Groceries", details: ["Removes the rule", "Keeps 48 categorized transactions"],
                risk: .high, confirmationPhrase: "DELETE"
            )))),
            ChatItem(id: "p3", .block(.approval(ApprovalBlock(title: "New rule", summary: "Categorize **Spotify** as Subscriptions.", status: .applied,
                                                              statusText: "Applied at 09:44 · 12 transactions changed")))),
            ChatItem(id: "o1", .block(.offer(OfferBlock(title: "Uncategorized payments", message: "November", icon: "tray.full", items: [
                .init(title: "Bol.com", detail: "3 Nov", value: .money(minor: -4_999, currency: "EUR")),
                .init(title: "Tikkie Jan", detail: "8 Nov", value: .money(minor: -1_250, currency: "EUR")),
            ], moreCount: 9, buttonTitle: "Start review")))),
            ChatItem(id: "a2", .activity("Read your programs · Read your workout history")),
            ChatItem(id: "m2", .assistant("Here is what I'd change", isStreaming: true)),
            ChatItem(id: "w1", .working("Checking budgets")),
            ChatItem(id: "e1", .error("You've reached your usage limit.", actionTitle: "Manage usage")),
            ChatItem(id: "ty", .typing),
        ], suggestions: ["Show it per month", "Make a rule for this", "What about December?"])
    }

    public static var empty: AssistantChatState {
        AssistantChatState(emptyState: EmptyState(icon: "sparkles", title: "Ask your coach",
                                                  message: "Programming, progression, technique or recovery.",
                                                  starters: ["Break a bench press plateau", "When should I deload?", "Cues for a deeper squat"]))
    }
}

@available(iOS 17.0, *)
#Preview("Everything") {
    let chat = AssistantChatViewController()
    chat.render(AssistantChatSamples.everything)
    return UINavigationController(rootViewController: chat)
}

@available(iOS 17.0, *)
#Preview("Bubbles, empty") {
    var theme = AssistantTheme()
    theme.layout.assistantStyle = .bubble
    let chat = AssistantChatViewController(theme: theme)
    chat.render(AssistantChatSamples.empty)
    return chat
}
#endif
