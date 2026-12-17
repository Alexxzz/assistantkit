#if canImport(UIKit)
import AssistantKitCore
import UIKit

/// One block outside the chat, for example every row of a long approval in a sheet after "Show all".
/// It looks the same as in the chat and sends the same actions.
///
/// ```swift
/// let view = AssistantBlockView(block: .approval(approval), itemId: "p12", theme: theme, presenter: self) { action in
///     presenter.handle(action)
/// }
/// ```
@MainActor
public final class AssistantBlockView: UIView {
    private let input = BlockInputStore()

    /// `presenter` shows the alerts a block needs, such as the confirmation phrase of a high-risk approval.
    /// `renderers` draws custom blocks, as `AssistantChatViewController.registerBlock` does in the chat.
    public init(block: ChatBlock, itemId: String, theme: AssistantTheme = AssistantTheme(), state: BlockState = BlockState(),
                hidesPrivateValues: Bool = false, presenter: UIViewController? = nil,
                renderers: [String: (CustomBlock, BlockContext) -> UIView] = [:],
                onAction: @escaping (ChatAction) -> Void) {
        super.init(frame: .zero)
        let context = BlockContext(theme: theme, itemId: itemId, state: state, hidesPrivateValues: hidesPrivateValues,
                                   sendAction: onAction, input: input, presenter: presenter)
        let content = BlockViewFactory.makeView(for: block, context: context, custom: renderers)
        addSubview(content)
        content.pinEdges(to: self)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
#endif
