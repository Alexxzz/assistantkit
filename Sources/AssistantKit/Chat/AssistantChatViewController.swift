#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// Everything the chat screen shows. The app builds it from its history and stream, and calls `render` on
/// each change.
public struct AssistantChatState: Equatable {
    public var items: [ChatItem]
    /// Replies the user can send with one tap, above the composer. Hidden while a reply streams.
    public var suggestions: [String]
    /// A reply runs: the send button becomes a stop button.
    public var isStreaming: Bool
    /// False turns the composer off, for example until the user signs in.
    public var canSend: Bool
    /// The app's privacy mode: private values in blocks show as dots.
    public var hidesPrivateValues: Bool
    /// Shown while there are no items.
    public var emptyState: EmptyState?

    public init(items: [ChatItem] = [], suggestions: [String] = [], isStreaming: Bool = false, canSend: Bool = true,
                hidesPrivateValues: Bool = false, emptyState: EmptyState? = nil) {
        self.items = items
        self.suggestions = suggestions
        self.isStreaming = isStreaming
        self.canSend = canSend
        self.hidesPrivateValues = hidesPrivateValues
        self.emptyState = emptyState
    }
}

/// The empty chat: an icon, a title, a line and starter questions.
public struct EmptyState: Equatable {
    public var icon: String?
    public var title: String
    public var message: String?
    /// Questions the user can start with. A tap sends `ChatAction.suggestion`.
    public var starters: [String]

    public init(icon: String? = nil, title: String, message: String? = nil, starters: [String] = []) {
        self.icon = icon
        self.title = title
        self.message = message
        self.starters = starters
    }
}

/// A chat screen: messages, rich blocks and a composer. It keeps no history and talks to no model: the app
/// renders an `AssistantChatState` and handles each `ChatAction`.
///
/// ```swift
/// let chat = AssistantChatViewController(theme: theme)
/// chat.onAction = { action in presenter.handle(action) }
/// chat.render(AssistantChatState(items: items, isStreaming: true))
/// ```
@MainActor
public final class AssistantChatViewController: UIViewController, UITableViewDelegate {
    public typealias BlockRenderer = (CustomBlock, BlockContext) -> UIView

    public let theme: AssistantTheme
    public var onAction: ((ChatAction) -> Void)?
    /// Clears the composer when the user sends. Put the text back with `composerText` if sending failed.
    public var clearsComposerOnSend = true

    private var state = AssistantChatState()
    private var hasRendered = false
    private let tableView = UITableView(frame: .zero, style: .plain)
    private lazy var composer = ComposerView(theme: theme)
    private var emptyView: EmptyStateView?
    private var dataSource: UITableViewDiffableDataSource<Int, String>!
    private var itemsById: [String: ChatItem] = [:]
    /// Measured row heights by id, so rows above keep their place when the table updates.
    private var heights: [String: CGFloat] = [:]
    private var renderers: [String: BlockRenderer] = [:]
    private let input = BlockInputStore()

    public init(theme: AssistantTheme = AssistantTheme()) {
        self.theme = theme
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Draws custom blocks of `type` with the app's own view.
    public func registerBlock(type: String, renderer: @escaping BlockRenderer) {
        renderers[type] = renderer
    }

    public var composerText: String {
        get { composer.text }
        set { composer.text = newValue }
    }

    public func focusComposer() { composer.focus() }

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = theme.colors.background

        tableView.delegate = self
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.keyboardDismissMode = .interactive
        tableView.allowsSelection = false
        if theme.layout.tapDismissesKeyboard {
            let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
            tap.cancelsTouchesInView = false
            tableView.addGestureRecognizer(tap)
        }
        tableView.register(MessageCell.self, forCellReuseIdentifier: MessageCell.reuseId)
        tableView.register(BlockCell.self, forCellReuseIdentifier: BlockCell.reuseId)
        tableView.register(ActivityCell.self, forCellReuseIdentifier: ActivityCell.reuseId)
        tableView.register(TypingCell.self, forCellReuseIdentifier: TypingCell.reuseId)
        tableView.register(StatusCell.self, forCellReuseIdentifier: StatusCell.reuseId)
        tableView.register(TimeCell.self, forCellReuseIdentifier: TimeCell.reuseId)
        dataSource = UITableViewDiffableDataSource(tableView: tableView) { [weak self] tableView, indexPath, id in
            guard let self, let item = self.itemsById[id] else { return UITableViewCell() }
            let cell = tableView.dequeueReusableCell(withIdentifier: Self.reuseId(for: item.content), for: indexPath)
            self.configure(cell, with: item)
            return cell
        }
        dataSource.defaultRowAnimation = .fade

        composer.onSend = { [weak self] text in self?.send(text) }
        composer.onStop = { [weak self] in self?.onAction?(.stop) }
        composer.onSuggestion = { [weak self] text in self?.onAction?(.suggestion(text)) }

        view.addSubview(tableView)
        view.addSubview(composer)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        composer.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            composer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        render(state)
    }

    override public func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // The table runs under the composer (Liquid Glass shows it through); its content ends above it.
        let covered = max(view.bounds.maxY - composer.frame.minY - view.safeAreaInsets.bottom, 0)
        if tableView.contentInset.bottom != covered {
            let wasAtBottom = isNearBottom
            let change = covered - tableView.contentInset.bottom
            tableView.contentInset.bottom = covered
            tableView.verticalScrollIndicatorInsets.bottom = covered
            if wasAtBottom {
                scrollToBottom(animated: false)
            } else if hasRendered {
                // The keyboard or a taller composer moved the bottom edge: the content moves with it, so the
                // messages the reader looked at stay in view.
                let inset = tableView.adjustedContentInset
                let maxOffset = max(tableView.contentSize.height + inset.bottom - tableView.bounds.height, -inset.top)
                tableView.contentOffset.y = min(max(tableView.contentOffset.y + change, -inset.top), maxOffset)
            }
        }
    }

    // MARK: - Rendering

    public func render(_ newState: AssistantChatState) {
        let previous = state
        state = newState
        guard isViewLoaded else { return }

        composer.configure(suggestions: newState.suggestions, isStreaming: newState.isStreaming, canSend: newState.canSend)
        renderEmptyState(newState)

        let stickToBottom = !hasRendered || isNearBottom || Self.lastUserId(previous.items) != Self.lastUserId(newState.items)
        var unique = Set<String>()
        let items = newState.items.filter { unique.insert($0.id).inserted }
        itemsById = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })

        var snapshot = NSDiffableDataSourceSnapshot<Int, String>()
        snapshot.appendSections([0])
        snapshot.appendItems(items.map(\.id))
        if hasRendered, previous.hidesPrivateValues == newState.hidesPrivateValues {
            // Only rows whose content changed are updated; the rest stay, so nothing jumps.
            // Reconfiguring keeps the cell, which needs the same cell class; other changes reload the row.
            let before = Dictionary(previous.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            let changed = items.filter { item in before[item.id].map { $0 != item } ?? false }
            let reconfigure = changed.filter { before[$0.id].map { Self.reuseId(for: $0.content) } == Self.reuseId(for: $0.content) }.map(\.id)
            snapshot.reconfigureItems(reconfigure)
            snapshot.reloadItems(changed.map(\.id).filter { !reconfigure.contains($0) })
            UIView.performWithoutAnimation {
                dataSource.apply(snapshot, animatingDifferences: false)
            }
        } else {
            dataSource.applySnapshotUsingReloadData(snapshot)
        }
        let removed = Set(previous.items.map(\.id)).subtracting(unique)
        removed.forEach { input.clear($0) }
        hasRendered = true
        if stickToBottom, previous.items != newState.items { scrollToBottom(animated: false) }
    }

    private func renderEmptyState(_ state: AssistantChatState) {
        guard let empty = state.emptyState, state.items.isEmpty else {
            tableView.backgroundView = nil
            emptyView = nil
            return
        }
        if emptyView?.state != empty {
            let view = EmptyStateView(state: empty, theme: theme) { [weak self] starter in self?.onAction?(.suggestion(starter)) }
            emptyView = view
            tableView.backgroundView = view
        }
        emptyView?.setEnabled(state.canSend && !state.isStreaming)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if clearsComposerOnSend { composer.text = "" }
        onAction?(.send(trimmed))
    }

    /// Whether the reader is at the end. While they scroll up to read, new text does not move them.
    private var isNearBottom: Bool {
        let visibleBottom = tableView.contentOffset.y + tableView.bounds.height - tableView.adjustedContentInset.bottom
        return visibleBottom >= tableView.contentSize.height - theme.spacing.xl * 3
    }

    private func scrollToBottom(animated: Bool) {
        let count = tableView.numberOfRows(inSection: 0)
        guard count > 0 else { return }
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: IndexPath(row: count - 1, section: 0), at: .bottom, animated: animated)
    }

    private static func lastUserId(_ items: [ChatItem]) -> String? {
        items.last { if case .user = $0.content { true } else { false } }?.id
    }

    // MARK: - Cells

    static func reuseId(for content: ChatItem.Content) -> String {
        switch content {
        case .user, .assistant: MessageCell.reuseId
        case .block: BlockCell.reuseId
        case .activity: ActivityCell.reuseId
        case .typing: TypingCell.reuseId
        case .working, .error: StatusCell.reuseId
        case .time: TimeCell.reuseId
        }
    }

    private func configure(_ cell: UITableViewCell, with item: ChatItem) {
        let onLink: (URL) -> Void = { [weak self] url in self?.onAction?(.link(url)) }
        switch item.content {
        case let .user(text):
            (cell as? MessageCell)?.configure(text: text, isUser: true, isStreaming: false, theme: theme, onLink: onLink)
        case let .assistant(text, isStreaming):
            (cell as? MessageCell)?.configure(text: text, isUser: false, isStreaming: isStreaming, theme: theme, onLink: onLink)
        case let .block(block, blockState):
            let context = BlockContext(theme: theme, itemId: item.id, state: blockState, hidesPrivateValues: state.hidesPrivateValues,
                                       sendAction: { [weak self] action in self?.handleBlockAction(action, block: block) },
                                       input: input, presenter: self)
            (cell as? BlockCell)?.configure(BlockViewFactory.makeView(for: block, context: context, custom: renderers), theme: theme)
        case let .activity(text):
            (cell as? ActivityCell)?.configure(text, theme: theme)
        case .typing:
            (cell as? TypingCell)?.configure(theme: theme)
        case let .working(text):
            (cell as? StatusCell)?.configure(text: text, isError: false, actionTitle: nil, theme: theme) {}
        case let .error(text, actionTitle):
            (cell as? StatusCell)?.configure(text: text, isError: true, actionTitle: actionTitle, theme: theme) { [weak self] in
                self?.onAction?(.errorAction(itemId: item.id))
            }
        case let .time(text):
            (cell as? TimeCell)?.configure(text, theme: theme)
        }
    }

    private func handleBlockAction(_ action: ChatAction, block: ChatBlock) {
        onAction?(action)
    }

    // MARK: - UITableViewDelegate

    public func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if let id = dataSource.itemIdentifier(for: indexPath) { heights[id] = cell.frame.height }
    }

    public func tableView(_ tableView: UITableView, didEndDisplaying cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if let id = dataSource.itemIdentifier(for: indexPath) { heights[id] = cell.frame.height }
    }

    /// A long press on a message offers Copy.
    public func tableView(_ tableView: UITableView, contextMenuConfigurationForRowAt indexPath: IndexPath,
                          point: CGPoint) -> UIContextMenuConfiguration? {
        guard theme.layout.allowsCopy, let id = dataSource.itemIdentifier(for: indexPath), let item = itemsById[id] else { return nil }
        let text: String
        switch item.content {
        case let .user(message), let .assistant(message, _): text = message
        default: return nil
        }
        return UIContextMenuConfiguration(actionProvider: { [theme] _ in
            UIMenu(children: [UIAction(title: theme.strings.copy, image: theme.icons.image(theme.icons.copy)) { _ in
                UIPasteboard.general.string = text
            }])
        })
    }

    public func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        dataSource.itemIdentifier(for: indexPath).flatMap { heights[$0] } ?? 88
    }
}

/// The empty chat: icon tile, title, message and starter questions as tappable rows.
final class EmptyStateView: UIView {
    let state: EmptyState
    private var starterButtons: [UIControl] = []

    init(state: EmptyState, theme: AssistantTheme, onStarter: @escaping (String) -> Void) {
        self.state = state
        super.init(frame: .zero)
        let stack = UIStackView(axis: .vertical, spacing: theme.spacing.s, alignment: .center)
        if let icon = state.icon {
            let tile = IconTile(theme: theme, icon: icon, color: theme.colors.accent, size: theme.sizes.iconTile * 1.75)
            stack.addArrangedSubview(tile)
            stack.setCustomSpacing(theme.spacing.l, after: tile)
        }
        let title = UILabel(font: theme.fonts.title, color: theme.colors.textPrimary, lines: 0, text: state.title)
        title.textAlignment = .center
        stack.addArrangedSubview(title)
        if let message = state.message {
            let label = UILabel(font: theme.fonts.callout, color: theme.colors.textSecondary, lines: 0, text: message)
            label.textAlignment = .center
            stack.addArrangedSubview(label)
        }
        if !state.starters.isEmpty {
            let starters = UIStackView(axis: .vertical, spacing: theme.spacing.s)
            for starter in state.starters {
                let control = OptionControl(option: .init(label: starter), style: .list, isMultiple: false, theme: theme,
                                            background: theme.colors.surface)
                control.addAction(UIAction { _ in onStarter(starter) }, for: .touchUpInside)
                starters.addArrangedSubview(control)
                starterButtons.append(control)
            }
            stack.setCustomSpacing(theme.spacing.xl, after: stack.arrangedSubviews.last ?? stack)
            stack.addArrangedSubview(starters)
            starters.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
        addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor, constant: -theme.spacing.xl * 2),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: theme.spacing.screenInset + theme.spacing.s),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -(theme.spacing.screenInset + theme.spacing.s)),
            stack.topAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.topAnchor, constant: theme.spacing.l),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setEnabled(_ enabled: Bool) {
        starterButtons.forEach { $0.isEnabled = enabled }
    }
}
#endif
