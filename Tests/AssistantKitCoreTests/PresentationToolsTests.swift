import AssistantKitCore
import XCTest

final class PresentationToolsTests: XCTestCase {
    func testDefaultToolsAreTheAskingToolsAndSuggestions() {
        XCTAssertEqual(PresentationTools.tools().map(\.name), ["ask_user", "ask_form", "ask_rating", "suggest_replies", "show_notice"])
        XCTAssertTrue(PresentationTools.handles("ask_user"))
        XCTAssertFalse(PresentationTools.handles("list_programs"))
    }

    func testParametersAreValidJSONSchemaObjects() throws {
        for tool in PresentationTools.tools(PresentationTools.Name.allCases) {
            XCTAssertEqual(tool.parameters["type"], "object", tool.name)
            let data = try JSONSerialization.data(withJSONObject: tool.parameters.foundationObject)
            XCTAssertFalse(data.isEmpty)
        }
    }

    func testAskUserBecomesChoicesAndEndsTheTurn() throws {
        let result = try PresentationTools.run(name: "ask_user", arguments: """
        {"question": "Which month?", "options": [{"label": "November"}, {"label": "December", "detail": "So far"}], "allows_other": true}
        """)
        XCTAssertTrue(result.endsTurn)
        guard case let .choices(choices)? = result.block else { return XCTFail("Expected choices") }
        XCTAssertEqual(choices.options.map(\.reply), ["November", "December"])
        XCTAssertEqual(choices.allowsOther, true)
    }

    func testAskUserWithOneOptionIsRefusedWithAnOutputForTheModel() {
        XCTAssertThrowsError(try PresentationTools.run(name: "ask_user", arguments: #"{"question": "?", "options": [{"label": "Only"}]}"#)) { error in
            XCTAssertEqual(error as? PresentationTools.Failure, .invalidArguments("Give at least two options."))
            XCTAssertTrue((error as? PresentationTools.Failure)?.output.contains("two options") == true)
        }
    }

    func testSuggestRepliesKeepsFourNonEmptyReplies() throws {
        let result = try PresentationTools.run(name: "suggest_replies", arguments: #"{"replies": ["A", " ", "B", "C", "D", "E"]}"#)
        XCTAssertNil(result.block)
        XCTAssertEqual(result.replies, ["A", "B", "C", "D"])
        XCTAssertFalse(result.endsTurn)
    }

    func testShowTableMapsPositionalRowsToColumns() throws {
        let result = try PresentationTools.run(name: "show_table", arguments: """
        {"columns": [{"key": "lift", "label": "Lift"}, {"key": "kg", "label": "kg", "kind": "number"}], "rows": [["Squat", 100], ["Bench", 80]]}
        """)
        guard case let .table(table)? = result.block else { return XCTFail("Expected a table") }
        XCTAssertEqual(table.rows, [["lift": .text("Squat"), "kg": .number(100)], ["lift": .text("Bench"), "kg": .number(80)]])
    }

    func testUnknownToolAndBadJSONFail() {
        XCTAssertThrowsError(try PresentationTools.run(name: "nope", arguments: "{}"))
        XCTAssertThrowsError(try PresentationTools.run(name: "ask_rating", arguments: "not json"))
    }
}
