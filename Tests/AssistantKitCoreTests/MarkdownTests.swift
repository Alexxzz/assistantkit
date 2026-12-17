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
