import Foundation

/// A small GitHub-flavoured Markdown parser for chat answers: paragraphs (line breaks kept), headings, nested
/// bullet and numbered lists, quotes, rules, fenced code and tables. Inline styles (bold, italic, code, links)
/// stay in the text and are styled when drawn.
public enum Markdown {
    public enum Alignment: String, Equatable, Sendable { case natural, center, right }

    public struct Table: Equatable, Sendable {
        public var header: [String]
        public var alignments: [Alignment]
        public var rows: [[String]]

        public init(header: [String], alignments: [Alignment], rows: [[String]]) {
            self.header = header
            self.alignments = alignments
            self.rows = rows
        }
    }

    public enum Block: Equatable, Sendable {
        /// Lines of one paragraph, joined with "\n".
        case paragraph(String)
        case heading(String, level: Int)
        case bullet(String, depth: Int)
        case numbered(String, String, depth: Int)
        case quote(String)
        case rule
        case code(String)
        case table(Table)
    }

    /// Splits text into blocks. Consecutive plain lines join into one paragraph.
    public static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var quote: [String] = []
        var code: [String]?
        let lines = text.components(separatedBy: "\n")

        func flush() {
            if !paragraph.isEmpty {
                blocks.append(.paragraph(paragraph.joined(separator: "\n")))
                paragraph = []
            }
            if !quote.isEmpty {
                blocks.append(.quote(quote.joined(separator: "\n")))
                quote = []
            }
        }

        var index = 0
        while index < lines.count {
            let rawLine = lines[index]
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            index += 1
            if line.hasPrefix("```") || line.hasPrefix("~~~") {
                if let lines = code {
                    blocks.append(.code(lines.joined(separator: "\n")))
                    code = nil
                } else {
                    flush()
                    code = []
                }
                continue
            }
            if code != nil {
                code?.append(rawLine)
                continue
            }
            if line.isEmpty {
                flush()
            } else if line.contains("|"), index < lines.count, let alignments = delimiterRow(lines[index]),
                      cells(line).count == alignments.count {
                flush()
                let header = cells(line)
                var rows: [[String]] = []
                index += 1
                while index < lines.count {
                    let body = lines[index].trimmingCharacters(in: .whitespaces)
                    guard !body.isEmpty, body.contains("|") else { break }
                    let row = cells(body)
                    rows.append((0..<header.count).map { $0 < row.count ? row[$0] : "" })
                    index += 1
                }
                blocks.append(.table(Table(header: header, alignments: alignments, rows: rows)))
            } else if isRule(line) {
                flush()
                blocks.append(.rule)
            } else if line.hasPrefix(">") {
                if !paragraph.isEmpty { flush() }
                quote.append(line.drop(while: { $0 == ">" }).trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("#") {
                flush()
                let level = line.prefix(while: { $0 == "#" }).count
                blocks.append(.heading(line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces), level: min(level, 6)))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") || line.hasPrefix("• ") {
                flush()
                blocks.append(.bullet(String(line.dropFirst(2)), depth: depth(of: rawLine)))
            } else if let marker = line.firstIndex(where: { $0 == "." || $0 == ")" }), !line[..<marker].isEmpty,
                      line[..<marker].allSatisfy(\.isNumber), line[line.index(after: marker)...].hasPrefix(" ") {
                flush()
                blocks.append(.numbered(String(line[..<marker]), String(line[line.index(marker, offsetBy: 2)...]),
                                        depth: depth(of: rawLine)))
            } else {
                if !quote.isEmpty { flush() }
                paragraph.append(line)
            }
        }
        if let lines = code { blocks.append(.code(lines.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    /// The cells of a table row, without the outer pipes.
    static func cells(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|"), !trimmed.hasSuffix("\\|") { trimmed.removeLast() }
        var cells: [String] = []
        var current = ""
        var escaped = false
        for character in trimmed {
            if escaped {
                current.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "|" {
                cells.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        cells.append(current.trimmingCharacters(in: .whitespaces))
        return cells
    }

    /// The column alignments when the line is a table's delimiter row (`| --- | :-: | --: |`).
    static func delimiterRow(_ line: String) -> [Alignment]? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("-"), trimmed.contains("|") || trimmed.hasPrefix(":") || trimmed.hasPrefix("-") else { return nil }
        var alignments: [Alignment] = []
        for cell in cells(trimmed) {
            guard !cell.isEmpty, cell.allSatisfy({ $0 == "-" || $0 == ":" }), cell.contains("-") else { return nil }
            switch (cell.hasPrefix(":"), cell.hasSuffix(":")) {
            case (true, true): alignments.append(.center)
            case (false, true): alignments.append(.right)
            default: alignments.append(.natural)
            }
        }
        return alignments
    }

    private static func isRule(_ line: String) -> Bool {
        let marks = line.filter { !$0.isWhitespace }
        guard marks.count >= 3, let first = marks.first, "-*_".contains(first) else { return false }
        return marks.allSatisfy { $0 == first }
    }

    /// Nesting of a list item: two spaces or a tab per level.
    private static func depth(of rawLine: String) -> Int {
        let indent = rawLine.prefix(while: { $0 == " " || $0 == "\t" }).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        return min(indent / 2, 4)
    }
}
