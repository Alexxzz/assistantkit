#if canImport(UIKit)
@testable import AssistantKit
import XCTest

/// Behaviour the apps relied on before they moved to AssistantKit: in-place streaming, cell changes,
/// copy, and blocks outside the chat.
@MainActor
final class ChatScreenTests: XCTestCase {
    private var window: UIWindow!

    override func tearDown() async throws {
        window?.isHidden = true
        window = nil
    }

    private func makeChat(theme: AssistantTheme = AssistantTheme()) -> AssistantChatViewController {
        let chat = AssistantChatViewController(theme: theme)
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = chat
        window.makeKeyAndVisible()
        chat.view.layoutIfNeeded()
        return chat
    }

    private func tableView(_ chat: AssistantChatViewController) throws -> UITableView {
        try XCTUnwrap(chat.view.subviews.compactMap { $0 as? UITableView }.first)
    }

    func testWorkingRowTurningIntoTheAnswerShowsTheAnswer() throws {
        let chat = makeChat()
        let question = ChatItem(id: "u1", .user("How did we do?"))
        chat.render(AssistantChatState(items: [question, ChatItem(id: "w", .working("Thinking"))], isStreaming: true))
        chat.view.layoutIfNeeded()
        chat.render(AssistantChatState(items: [question, ChatItem(id: "a1", .assistant("Hi", isStreaming: true))], isStreaming: true))
        chat.view.layoutIfNeeded()
        XCTAssertTrue(try tableView(chat).cellForRow(at: IndexPath(row: 1, section: 0)) is MessageCell)
    }

    func testStreamingTextUpdatesTheRowInPlace() throws {
        let chat = makeChat()
        let question = ChatItem(id: "u1", .user("How did we do?"))
        chat.render(AssistantChatState(items: [question, ChatItem(id: "draft", .assistant("Spending", isStreaming: true))], isStreaming: true))
        chat.view.layoutIfNeeded()
        let table = try tableView(chat)
        let questionCell = table.cellForRow(at: IndexPath(row: 0, section: 0))
        let answerCell = table.cellForRow(at: IndexPath(row: 1, section: 0))

        chat.render(AssistantChatState(items: [question, ChatItem(id: "draft", .assistant(
            "Spending went down\n\n| A | B |\n| - | - |\n| 1 | 2 |", isStreaming: true))], isStreaming: true))
        chat.view.layoutIfNeeded()

        XCTAssertTrue(table.cellForRow(at: IndexPath(row: 0, section: 0)) === questionCell)
        let answer = try XCTUnwrap(table.cellForRow(at: IndexPath(row: 1, section: 0)))
        XCTAssertTrue(answer === answerCell, "The growing answer keeps its cell")
        XCTAssertFalse(answer.contentView.allSubviews.compactMap { $0 as? TableGridView }.isEmpty)
    }

    func testEachRowKindUsesItsCellClass() {
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .user("")), MessageCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .assistant("")), MessageCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .block(.markdown(.init(text: "")))), BlockCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .activity("")), ActivityCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .typing), TypingCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .working("")), StatusCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .error("")), StatusCell.reuseId)
        XCTAssertEqual(AssistantChatViewController.reuseId(for: .time("")), TimeCell.reuseId)
    }

    func testMessagesOfferCopyAndBlocksDoNot() throws {
        let chat = makeChat()
        chat.render(AssistantChatState(items: [ChatItem(id: "u", .user("Hi")), ChatItem(id: "n", .block(.notice(.init(text: "Note"))))]))
        chat.view.layoutIfNeeded()
        let table = try tableView(chat)
        XCTAssertNotNil(chat.tableView(table, contextMenuConfigurationForRowAt: IndexPath(row: 0, section: 0), point: .zero))
        XCTAssertNil(chat.tableView(table, contextMenuConfigurationForRowAt: IndexPath(row: 1, section: 0), point: .zero))

        var theme = AssistantTheme()
        theme.layout.allowsCopy = false
        let noCopy = makeChat(theme: theme)
        noCopy.render(AssistantChatState(items: [ChatItem(id: "u", .user("Hi"))]))
        noCopy.view.layoutIfNeeded()
        XCTAssertNil(noCopy.tableView(try tableView(noCopy), contextMenuConfigurationForRowAt: IndexPath(row: 0, section: 0), point: .zero))
    }

    func testErrorButtonSendsItsAction() throws {
        let chat = makeChat()
        var actions: [ChatAction] = []
        chat.onAction = { actions.append($0) }
        chat.render(AssistantChatState(items: [ChatItem(id: "error", .error("Limit reached", actionTitle: "Manage usage"))]))
        chat.view.layoutIfNeeded()
        let cell = try XCTUnwrap(try tableView(chat).cellForRow(at: IndexPath(row: 0, section: 0)))
        let button = try XCTUnwrap(cell.contentView.allSubviews.compactMap { $0 as? AssistantButton }.first)
        button.sendActions(for: .touchUpInside)
        XCTAssertEqual(actions, [.errorAction(itemId: "error")])
    }

    func testBlockViewOutsideTheChatSendsDecisionsAndShowsEveryRow() throws {
        let rows = (1...6).map { ApprovalBlock.Row(kind: .changed, title: "Row \($0)", before: "a", after: "b") }
        var actions: [ChatAction] = []
        let view = AssistantBlockView(block: .approval(ApprovalBlock(title: "Change", groups: [.init(rows: rows)], approveTitle: "Apply")),
                                      itemId: "p1") { actions.append($0) }
        XCTAssertEqual(view.allSubviews.compactMap { $0 as? ChangeRowView }.count, 6)
        let apply = try XCTUnwrap(view.allSubviews.compactMap { $0 as? AssistantButton }.last)
        apply.sendActions(for: .touchUpInside)
        XCTAssertEqual(actions, [.decide(itemId: "p1", approve: true, confirmation: nil)])
    }

    func testContentMovesWithTheBottomEdgeWhenTheComposerGrows() throws {
        let chat = makeChat()
        let items = (0..<40).map { ChatItem(id: "m\($0)", .assistant("Message \($0)")) }
        chat.render(AssistantChatState(items: items))
        chat.view.layoutIfNeeded()
        let table = try tableView(chat)
        table.contentOffset.y = 100
        let before = table.contentOffset.y
        let oldInset = table.contentInset.bottom
        chat.composerText = Array(repeating: "line", count: 4).joined(separator: "\n")
        chat.view.setNeedsLayout()
        chat.view.layoutIfNeeded()
        let grew = table.contentInset.bottom - oldInset
        XCTAssertGreaterThan(grew, 0)
        XCTAssertEqual(table.contentOffset.y, before + grew, accuracy: 0.5)
    }

    /// The app renders in viewDidLoad, before the screen has its size, as on a real launch.
    func testEmptyStateRenderedBeforeLayoutUsesTheFullWidthAndStaysBelowTheBar() throws {
        let chat = AssistantChatViewController()
        let host = UIViewController()
        host.title = "New conversation"
        let navigation = UINavigationController(rootViewController: host)
        host.loadViewIfNeeded()
        host.addChild(chat)
        host.view.addSubview(chat.view)
        chat.view.frame = .zero
        chat.render(AssistantChatState(emptyState: EmptyState(
            icon: "bubble.left.and.text.bubble.right", title: "Ask the consultant",
            message: "Ask about your spending, budgets or transactions. Your questions and the data the consultant looks up are sent to the model you chose. IBANs, account and card numbers are never sent.",
            starters: ["How did last month go compared with the month before?", "Where can we save 200 euro per month?",
                       "Show our spending per month this year", "Which transactions are still uncategorized?",
                       "Suggest rules for recurring merchants"])))
        chat.view.pinEdges(to: host.view)
        chat.didMove(toParent: host)
        window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        window.layoutIfNeeded()

        let empty = try XCTUnwrap(chat.view.subviews.compactMap { $0 as? EmptyStateView }.first)
        let labels = empty.allSubviews.compactMap { $0 as? UILabel }
        let title = try XCTUnwrap(labels.first { $0.text == "Ask the consultant" })
        XCTAssertLessThan(title.bounds.height, title.font.lineHeight * 1.5, "The title wraps in a narrow column")
        let message = try XCTUnwrap(labels.first { $0.text?.hasPrefix("Ask about") == true })
        XCTAssertGreaterThan(message.bounds.width, 250, "The message wraps in a narrow column")
        let starter = try XCTUnwrap(labels.first { $0.text?.hasPrefix("How did last month") == true })
        XCTAssertFalse(starter.isTruncated, "A long starter wraps instead of being cut")
        let icon = try XCTUnwrap(empty.allSubviews.first { $0 is IconTile })
        let iconTop = icon.convert(icon.bounds, to: window).minY
        XCTAssertGreaterThanOrEqual(iconTop, host.view.safeAreaInsets.top, "The icon sits under the navigation bar")
    }

    func testStatusBadgeCanBeTurnedOff() {
        var theme = AssistantTheme()
        let block = ChatBlock.approval(ApprovalBlock(title: "Change"))
        XCTAssertFalse(AssistantBlockView(block: block, itemId: "p", theme: theme) { _ in }.allSubviews.compactMap { $0 as? StatusBadge }.isEmpty)
        theme.layout.showsStatusBadge = false
        XCTAssertTrue(AssistantBlockView(block: block, itemId: "p", theme: theme) { _ in }.allSubviews.compactMap { $0 as? StatusBadge }.isEmpty)
    }
}

extension UILabel {
    var isTruncated: Bool {
        guard let text, let font, bounds.width > 0 else { return false }
        let needed = (text as NSString).boundingRect(with: CGSize(width: bounds.width, height: .greatestFiniteMagnitude),
                                                     options: .usesLineFragmentOrigin, attributes: [.font: font], context: nil).height
        return needed > bounds.height + 1
    }
}

extension UIView {
    var allSubviews: [UIView] { subviews + subviews.flatMap(\.allSubviews) }
}
#endif
