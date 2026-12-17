#if canImport(UIKit)
@testable import AssistantKit
import AssistantKitCore
import XCTest

/// Renders the sample conversation with a few themes, to check that every block lays out, and writes PNGs to
/// `$ASSISTANTKIT_GALLERY` (or the temporary folder) for a look by eye.
@MainActor
final class GalleryTests: XCTestCase {
    private var outputFolder: URL {
        let path = ProcessInfo.processInfo.environment["ASSISTANTKIT_GALLERY"] ?? NSTemporaryDirectory()
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    func testSampleConversationRendersInEveryStyle() throws {
        var bubbles = AssistantTheme()
        bubbles.layout.assistantStyle = .bubble
        bubbles.layout.composerStyle = .filled
        var custom = AssistantTheme()
        custom.colors.accent = UIColor(red: 0.03, green: 0.41, blue: 0.37, alpha: 1)
        custom.colors.userBubble = custom.colors.accent
        custom.fonts.body = UIFont(name: "Georgia", size: 17) ?? custom.fonts.body
        custom.radius.card = 8
        custom.spacing.screenInset = 20

        for (name, theme, style) in [("plain-light", AssistantTheme(), UIUserInterfaceStyle.light),
                                     ("plain-dark", AssistantTheme(), .dark),
                                     ("bubbles-light", bubbles, .light),
                                     ("custom-light", custom, .light)] {
            let image = render(AssistantChatSamples.everything, theme: theme, style: style, height: 7200)
            try write(image, name: "gallery-\(name)")
        }
        try write(render(AssistantChatSamples.empty, theme: bubbles, style: .light, height: 844), name: "gallery-empty")
    }

    func testPrivacyHidesPrivateValues() {
        let chat = AssistantChatViewController()
        var state = AssistantChatState(items: [ChatItem(id: "k", .block(.kpis(KPIBlock(tiles: [
            .init(label: "Income", value: .money(minor: 100_000, currency: "EUR"), isPrivate: true),
        ]))))])
        state.hidesPrivateValues = true
        let window = host(chat, height: 600)
        chat.render(state)
        window.layoutIfNeeded()
        XCTAssertTrue(labels(in: chat.view).contains("••••"))
        XCTAssertFalse(labels(in: chat.view).contains { $0.contains("1,000") || $0.contains("1.000") })
    }

    func testChoosingAnOptionSendsItsReply() throws {
        let chat = AssistantChatViewController()
        var actions: [ChatAction] = []
        chat.onAction = { actions.append($0) }
        let window = host(chat, height: 600)
        chat.render(AssistantChatState(items: [ChatItem(id: "q", .block(.choices(ChoicesBlock(question: "Which?", options: [
            .init(label: "First", value: "one"), .init(label: "Second"),
        ]))))]))
        window.layoutIfNeeded()
        let option = try XCTUnwrap(subviews(of: OptionControl.self, in: chat.view).first)
        option.sendActions(for: .touchUpInside)
        XCTAssertEqual(actions, [.choose(itemId: "q", values: ["one"])])
    }

    func testMultipleChoiceSendsPicksInOptionOrder() throws {
        let chat = AssistantChatViewController()
        var actions: [ChatAction] = []
        chat.onAction = { actions.append($0) }
        let window = host(chat, height: 800)
        chat.render(AssistantChatState(items: [ChatItem(id: "q", .block(.choices(ChoicesBlock(question: "Which?", options: [
            .init(label: "A"), .init(label: "B"), .init(label: "C"),
        ], multiple: true))))]))
        window.layoutIfNeeded()
        let options = subviews(of: OptionControl.self, in: chat.view)
        options[2].sendActions(for: .touchUpInside)
        options[0].sendActions(for: .touchUpInside)
        XCTAssertTrue(actions.isEmpty, "Picks wait for Send")
        let send = try XCTUnwrap(subviews(of: AssistantButton.self, in: chat.view).first)
        send.sendActions(for: .touchUpInside)
        XCTAssertEqual(actions, [.choose(itemId: "q", values: ["A", "C"])])
    }

    // MARK: - Helpers

    private func host(_ controller: UIViewController, height: CGFloat) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: height))
        window.rootViewController = controller
        window.isHidden = false
        controller.view.layoutIfNeeded()
        return window
    }

    private func render(_ state: AssistantChatState, theme: AssistantTheme, style: UIUserInterfaceStyle, height: CGFloat) -> UIImage {
        let chat = AssistantChatViewController(theme: theme)
        let window = host(chat, height: height)
        window.overrideUserInterfaceStyle = style
        chat.render(state)
        window.layoutIfNeeded()
        // Let Swift Charts and the table settle.
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        window.layoutIfNeeded()
        if let table = subviews(of: UITableView.self, in: chat.view).first { table.contentOffset = .zero }
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        // Package tests have no window scene, so `drawHierarchy` draws nothing; render the layers instead.
        return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { context in
            chat.view.backgroundColor?.resolvedColor(with: chat.traitCollection).setFill()
            context.fill(window.bounds)
            chat.view.layer.render(in: context.cgContext)
        }
    }

    private func write(_ image: UIImage, name: String) throws {
        try FileManager.default.createDirectory(at: outputFolder, withIntermediateDirectories: true)
        try XCTUnwrap(image.pngData()).write(to: outputFolder.appendingPathComponent("\(name).png"))
    }

    private func subviews<T: UIView>(of type: T.Type, in view: UIView) -> [T] {
        view.subviews.flatMap { subview -> [T] in ((subview as? T).map { [$0] } ?? []) + subviews(of: type, in: subview) }
            .sorted { $0.convert($0.bounds.origin, to: nil).y < $1.convert($1.bounds.origin, to: nil).y }
    }

    private func labels(in view: UIView) -> [String] {
        subviews(of: UILabel.self, in: view).compactMap(\.text)
    }
}
#endif
