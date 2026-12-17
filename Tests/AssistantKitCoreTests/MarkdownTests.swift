import AssistantKitCore
import XCTest

final class MarkdownTests: XCTestCase {
    func testParsesBlocks() {
        let blocks = Markdown.blocks("""
        ## Summary
        First line
        second line

        - one
          - nested
        1. first
        > quoted
        ---
        ```
        code
        ```
        | Name | Amount |
        | --- | ---: |
        | Rent | €950 |
        """)
        XCTAssertEqual(blocks, [
            .heading("Summary", level: 2),
            .paragraph("First line\nsecond line"),
            .bullet("one", depth: 0),
            .bullet("nested", depth: 1),
            .numbered("1", "first", depth: 0),
            .quote("quoted"),
            .rule,
            .code("code"),
            .table(Markdown.Table(header: ["Name", "Amount"], alignments: [.natural, .right], rows: [["Rent", "€950"]])),
        ])
    }

    func testAnUnfinishedCodeFenceStillShowsWhileStreaming() {
        XCTAssertEqual(Markdown.blocks("Text\n```\nlet a = 1"), [.paragraph("Text"), .code("let a = 1")])
    }

    func testEscapedPipeStaysInTheCell() {
        XCTAssertEqual(Markdown.blocks("| A |\n| - |\n| x \\| y |"),
                       [.table(Markdown.Table(header: ["A"], alignments: [.natural], rows: [["x | y"]]))])
    }
}

/// Cases from Finance Tracker's consultant chat, which used this parser before it moved here.
final class ConsultantMarkdownTests: XCTestCase {
    func testListsCodeAndBreaks() {
        XCTAssertEqual(Markdown.blocks("# Summary\nSpending went **down**.\nIt was lower than usual.\n\n- Groceries\n* Rent\n2. Second\n```\ncode line\n```"), [
            .heading("Summary", level: 1),
            .paragraph("Spending went **down**.\nIt was lower than usual."),
            .bullet("Groceries", depth: 0),
            .bullet("Rent", depth: 0),
            .numbered("2", "Second", depth: 0),
            .code("code line"),
        ])
    }

    func testTablesAlignAndPadShortRows() {
        XCTAssertEqual(Markdown.blocks("Here is the split:\n\n| Category | Amount | Share |\n|:---------|-------:|:-----:|\n| Groceries | €412.50 | 31% |\n| Rent \\| home | €950.00 |\nThanks"), [
            .paragraph("Here is the split:"),
            .table(Markdown.Table(header: ["Category", "Amount", "Share"], alignments: [.natural, .right, .center],
                                  rows: [["Groceries", "€412.50", "31%"], ["Rent | home", "€950.00", ""]])),
            .paragraph("Thanks"),
        ])
    }

    func testPipesWithoutADelimiterRowAreText() {
        XCTAssertEqual(Markdown.blocks("a | b\nc | d"), [.paragraph("a | b\nc | d")])
    }

    func testQuotesRulesAndParenthesisNumbers() {
        XCTAssertEqual(Markdown.blocks("> Note\n\n---\n- One\n  - Inner\n1) First"), [
            .quote("Note"), .rule, .bullet("One", depth: 0), .bullet("Inner", depth: 1), .numbered("1", "First", depth: 0),
        ])
    }
}
