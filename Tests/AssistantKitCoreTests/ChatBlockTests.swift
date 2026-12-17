import AssistantKitCore
import XCTest

final class ChatBlockTests: XCTestCase {
    private func decode(_ json: String) throws -> ChatBlock {
        try ChatBlock.decoder.decode(ChatBlock.self, from: Data(json.utf8))
    }

    func testDecodesKnownTypesWithSnakeCaseKeys() throws {
        let block = try decode("""
        {"type": "kpis", "title": "December", "tiles": [
          {"label": "Spent", "value": {"kind": "money", "minor": 123456, "currency": "EUR"},
           "delta": {"kind": "money", "minor": -5000, "currency": "EUR"}, "good": "down", "is_private": true}
        ]}
        """)
        guard case let .kpis(kpis) = block else { return XCTFail("Expected kpis, got \(block)") }
        XCTAssertEqual(kpis.title, "December")
        XCTAssertEqual(kpis.tiles.first?.value, .money(minor: 123_456, currency: "EUR"))
        XCTAssertEqual(kpis.tiles.first?.isPrivate, true)
        XCTAssertEqual(kpis.tiles.first?.isGood, true, "Spending went down, and down is good")
    }

    func testUnknownTypeDecodesAsCustomBlock() throws {
        let block = try decode(#"{"type": "workout_summary", "sets": 12}"#)
        XCTAssertEqual(block, .custom(CustomBlock(type: "workout_summary", data: ["type": "workout_summary", "sets": 12])))
        XCTAssertEqual(block.type, "workout_summary")
    }

    func testEncodeAndDecodeKeepEveryBlock() throws {
        let blocks: [ChatBlock] = [
            .markdown(MarkdownBlock(title: "Note", text: "**Hi**")),
            .table(TableBlock(columns: [.init(key: "name", label: "Name"), .init(key: "amount", label: "Amount", kind: .money)],
                              rows: [["name": .text("Rent"), "amount": .money(minor: 95_000, currency: "EUR")]])),
            .chart(ChartBlock(kind: .bar, labels: ["Jan", "Feb"], series: [.init(name: "Spent", values: [1, 2])], valueKind: .money)),
            .notice(NoticeBlock(tone: .warning, title: "Heads up", text: "Text")),
            .offer(OfferBlock(title: "Review", items: [.init(title: "Shop", value: .money(minor: -1299, currency: "EUR"))],
                              moreCount: 3, buttonTitle: "Start")),
            .choices(ChoicesBlock(question: "Which?", options: [.init(label: "A"), .init(label: "B", value: "b")], multiple: true,
                                  style: .chips, allowsOther: true)),
            .form(FormBlock(fields: [.init(id: "weight", label: "Weight", kind: .number, unit: "kg", isRequired: true)])),
            .rating(RatingBlock(question: "How hard?", scale: .ten, lowLabel: "Easy", highLabel: "Hard")),
            .approval(ApprovalBlock(title: "Proposed change", groups: [.init(rows: [.init(kind: .added, title: "Squat", after: "3×5")])],
                                    risk: .high, confirmationPhrase: "DELETE")),
            .custom(CustomBlock(type: "thing", data: ["type": "thing", "count": 2])),
        ]
        for block in blocks {
            let data = try ChatBlock.encoder.encode(block)
            XCTAssertEqual(try ChatBlock.decoder.decode(ChatBlock.self, from: data), block, String(decoding: data, as: UTF8.self))
        }
    }

    func testChatValueReadsPlainAndTaggedJSON() throws {
        let values = try JSONDecoder().decode([ChatValue].self, from: Data(#"["Rent", 12.5, {"kind": "percent", "value": 0.25}, {"kind": "date", "value": "2026-12-01"}]"#.utf8))
        XCTAssertEqual(values, [.text("Rent"), .number(12.5), .percent(0.25), .date("2026-12-01")])
    }

    func testTableFromServerRowsReadsCellsByColumnKind() {
        let table = TableBlock(columns: [.init(key: "category", label: "Category"), .init(key: "amount_cents", label: "Amount", kind: .money),
                                         .init(key: "share", label: "Share", kind: .percent)],
                               jsonRows: [["category": "Food", "amount_cents": 4250, "share": 12.5]], percentIsWhole: true)
        XCTAssertEqual(table.rows, [["category": .text("Food"), "amount_cents": .money(minor: 4250, currency: "EUR"), "share": .percent(0.125)]])
    }

    func testKPIGoodnessFollowsDirection() {
        XCTAssertEqual(KPIBlock.Tile(label: "Income", value: .number(1), delta: .number(5), good: .up).isGood, true)
        XCTAssertEqual(KPIBlock.Tile(label: "Income", value: .number(1), delta: .number(-5), good: .up).isGood, false)
        XCTAssertNil(KPIBlock.Tile(label: "Income", value: .number(1), delta: .number(0), good: .up).isGood)
        XCTAssertNil(KPIBlock.Tile(label: "Income", value: .number(1), delta: .number(5)).isGood)
    }

    func testReplyTextTurnsAnswersIntoMessages() {
        let form = ChatBlock.form(FormBlock(fields: [.init(id: "weight", label: "Bodyweight", kind: .number, unit: "kg"),
                                                     .init(id: "beginner", label: "Beginner", kind: .toggle)]))
        XCTAssertEqual(ChatAction.submitForm(itemId: "f", values: ["weight": 82.5, "beginner": true]).replyText(for: form),
                       "Bodyweight: 82.5 kg\nBeginner: yes")
        XCTAssertEqual(ChatAction.choose(itemId: "c", values: ["A", "C"]).replyText(for: nil), "A, C")
        XCTAssertEqual(ChatAction.rate(itemId: "r", value: 4).replyText(for: .rating(RatingBlock(question: "?", scale: .stars))), "4 / 5")
        XCTAssertEqual(ChatAction.rate(itemId: "r", value: 2).replyText(for: .rating(RatingBlock(question: "?", scale: .thumbs))), "👍")
        XCTAssertNil(ChatAction.stop.replyText(for: nil))
    }
}
