import AppKit
import CoreText

enum MD {
    static let taskScheme = "qorsar-task"

    private static let headingPattern = expression(#"^(#{1,6})\s+(.*)"#)
    private static let taskPattern = expression(#"^(\s*)[-*+]\s+\[( |x|X)\]\s*(.*)"#)
    private static let bulletPattern = expression(#"^(\s*)[-*+]\s+(.*)"#)
    private static let orderedPattern = expression(#"^(\s*)(\d+[.)])\s+(.*)"#)
    private static let quotePattern = expression(#"^>\s?(.*)"#)
    private static let rulePattern = expression(#"^(-{3,}|\*{3,}|_{3,})$"#)
    private static let headingScales: [CGFloat] = [1.45, 1.25, 1.12, 1.05, 1, 1]
    private static let taskFont: NSFont = {
        let font = Theme.font
        let ctFont = CTFontCreateWithName(font.fontName as CFString, font.pointSize, nil)
        let characters = Array("☐☑".utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        if CTFontGetGlyphsForCharacters(ctFont, characters, &glyphs, characters.count) {
            return font
        }
        // Use a text glyph so the checkbox respects its foreground color.
        return NSFont(name: "AppleSymbols", size: font.pointSize) ?? font
    }()

    private static func expression(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern)
    }

    private static func match(_ pattern: NSRegularExpression?, in line: String) -> NSTextCheckingResult? {
        pattern?.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
    }

    private static func capture(_ index: Int, of match: NSTextCheckingResult, in line: String) -> String {
        guard let range = Range(match.range(at: index), in: line) else { return "" }
        return String(line[range])
    }

    static func toggleTask(in line: String) -> String? {
        guard let match = match(taskPattern, in: line),
              let range = Range(match.range(at: 2), in: line) else { return nil }
        return line.replacingCharacters(in: range, with: line[range] == " " ? "x" : " ")
    }

    static func render(_ src: String) -> NSAttributedString {
        let result = NSMutableAttributedString()
        var code = false
        var separator: NSAttributedString?

        for (i, line) in src.components(separatedBy: "\n").enumerated() {
            if line.hasPrefix("\u{60}\u{60}\u{60}") {
                code.toggle()
                continue
            }

            if let separator { result.append(separator) }
            var attrs = Theme.textAttributes

            if code {
                attrs[.font] = Theme.mono(14)
                attrs[.foregroundColor] = Theme.yellow
                attrs[.backgroundColor] = Theme.codeBg
                result.append(NSAttributedString(string: line, attributes: attrs))
            } else if let heading = match(headingPattern, in: line) {
                let level = capture(1, of: heading, in: line).count
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineHeightMultiple = Theme.lineHeightMultiple
                paragraph.paragraphSpacingBefore = 6
                attrs[.paragraphStyle] = paragraph
                attrs[.font] = Theme.mono(Theme.fontSize * headingScales[level - 1], "Bold")
                attrs[.foregroundColor] = Theme.bold
                result.append(scan(capture(2, of: heading, in: line)[...], attrs, bold: true))
            } else if let task = match(taskPattern, in: line) {
                let checked = capture(2, of: task, in: line) != " "
                let prefix = checked ? "☑ " : "☐ "
                let indent = capture(1, of: task, in: line)
                attrs[.paragraphStyle] = listParagraph(prefix: "☐ ", indent: indent, font: taskFont)
                var prefixAttrs = attrs
                prefixAttrs[.font] = taskFont
                prefixAttrs[.foregroundColor] = checked ? Theme.green : Theme.dim
                prefixAttrs[.link] = URL(string: "\(taskScheme)://\(i)")
                appendIndent(indent, to: result, attrs: attrs)
                result.append(NSAttributedString(string: prefix, attributes: prefixAttrs))
                if checked {
                    attrs[.foregroundColor] = Theme.faint
                    attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                }
                result.append(inline(capture(3, of: task, in: line), attrs))
            } else if let bullet = match(bulletPattern, in: line) {
                appendList(prefix: "• ", match: bullet, line: line, textIndex: 2, to: result, attrs: &attrs)
            } else if let ordered = match(orderedPattern, in: line) {
                let prefix = capture(2, of: ordered, in: line) + " "
                appendList(prefix: prefix, match: ordered, line: line, textIndex: 3, to: result, attrs: &attrs)
            } else if let quote = match(quotePattern, in: line) {
                var prefixAttrs = attrs
                prefixAttrs[.foregroundColor] = Theme.faint
                result.append(NSAttributedString(string: "│ ", attributes: prefixAttrs))
                attrs[.font] = Theme.mono(Theme.fontSize, "Italic")
                attrs[.foregroundColor] = Theme.dim
                result.append(scan(capture(1, of: quote, in: line)[...], attrs, italic: true))
            } else if match(rulePattern, in: line) != nil {
                attrs[.foregroundColor] = Theme.faint
                result.append(NSAttributedString(string: String(repeating: "─", count: 40), attributes: attrs))
            } else {
                result.append(inline(line, attrs))
            }

            separator = NSAttributedString(string: "\n", attributes: attrs)
        }
        return result
    }

    private static func listParagraph(prefix: String, indent: String, font: NSFont = Theme.font) -> NSParagraphStyle {
        let offset = CGFloat(indent.filter { $0 == " " }.count / 2) * 16
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = Theme.lineHeightMultiple
        paragraph.firstLineHeadIndent = 0
        paragraph.headIndent = offset + (prefix as NSString).size(withAttributes: [.font: font]).width
        if offset > 0 {
            paragraph.tabStops = [NSTextTab(textAlignment: .left, location: offset)]
        }
        return paragraph
    }

    private static func appendIndent(
        _ indent: String, to result: NSMutableAttributedString, attrs: [NSAttributedString.Key: Any]
    ) {
        if indent.filter({ $0 == " " }).count >= 2 {
            result.append(NSAttributedString(string: "\t", attributes: attrs))
        }
    }

    private static func appendList(
        prefix: String, match: NSTextCheckingResult, line: String, textIndex: Int,
        to result: NSMutableAttributedString, attrs: inout [NSAttributedString.Key: Any]
    ) {
        let indent = capture(1, of: match, in: line)
        attrs[.paragraphStyle] = listParagraph(prefix: prefix, indent: indent)
        appendIndent(indent, to: result, attrs: attrs)
        var prefixAttrs = attrs
        prefixAttrs[.foregroundColor] = Theme.link
        result.append(NSAttributedString(string: prefix, attributes: prefixAttrs))
        result.append(inline(capture(textIndex, of: match, in: line), attrs))
    }

    static func inline(_ s: String, _ attrs: [NSAttributedString.Key: Any]) -> NSAttributedString {
        scan(s[...], attrs)
    }

    private static func scan(
        _ s: Substring, _ attrs: [NSAttributedString.Key: Any], bold: Bool = false, italic: Bool = false
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        let codeMarker: Character = "\u{60}"
        var index = s.startIndex
        var literalStart = index

        while index < s.endIndex {
            let tail = s[index...]
            let next = s.index(after: index)
            var token: NSAttributedString?
            var end = next

            if s[index] == codeMarker, let close = s[next...].firstIndex(of: codeMarker) {
                var codeAttrs = attrs
                codeAttrs[.font] = Theme.mono(14)
                codeAttrs[.foregroundColor] = Theme.yellow
                codeAttrs[.backgroundColor] = Theme.codeBg
                token = NSAttributedString(string: String(s[next..<close]), attributes: codeAttrs)
                end = s.index(after: close)
            } else if s[index] == "*" || s[index] == "_" {
                let marker = s[index]
                let count = next < s.endIndex && s[next] == marker ? 2 : 1
                let start = s.index(index, offsetBy: count)
                let atBoundary = index == s.startIndex || !isWord(s[s.index(before: index)])
                if marker != "_" || count == 2 || atBoundary,
                   let closing = emphasisEnd(in: s, from: start, marker: marker, count: count) {
                    let tokenBold = bold || count == 2
                    let tokenItalic = italic || count == 1
                    var emphasisAttrs = attrs
                    let size = (attrs[.font] as? NSFont)?.pointSize ?? Theme.fontSize
                    let style = tokenBold ? (tokenItalic ? "BoldItalic" : "Bold") : "Italic"
                    emphasisAttrs[.font] = Theme.mono(size, style)
                    if tokenBold { emphasisAttrs[.foregroundColor] = Theme.bold }
                    token = scan(s[start..<closing.lowerBound], emphasisAttrs, bold: tokenBold, italic: tokenItalic)
                    end = closing.upperBound
                } else {
                    end = start
                }
            } else if s[index] == "[",
                      let labelEnd = s[next...].firstIndex(of: "]"),
                      s[s.index(after: labelEnd)...].first == "(" {
                let urlStart = s.index(labelEnd, offsetBy: 2)
                if let urlEnd = s[urlStart...].firstIndex(of: ")"),
                   let url = URL(string: String(s[urlStart..<urlEnd])), urlStart < urlEnd {
                    token = link(String(s[next..<labelEnd]), url: url, attrs: attrs)
                    end = s.index(after: urlEnd)
                }
            } else if tail.hasPrefix("http://") || tail.hasPrefix("https://") {
                let urlEnd = tail.firstIndex(where: \.isWhitespace) ?? s.endIndex
                let label = String(s[index..<urlEnd])
                if let url = URL(string: label), url.host != nil {
                    token = link(label, url: url, attrs: attrs)
                    end = urlEnd
                }
            }

            if let token {
                result.append(NSAttributedString(string: String(s[literalStart..<index]), attributes: attrs))
                result.append(token)
                literalStart = end
            }
            index = end
        }

        result.append(NSAttributedString(string: String(s[literalStart...]), attributes: attrs))
        return result
    }

    private static func emphasisEnd(
        in s: Substring, from start: String.Index, marker: Character, count: Int
    ) -> Range<String.Index>? {
        var index = start
        while index < s.endIndex {
            if s[index] == "\u{60}", let close = s[s.index(after: index)...].firstIndex(of: "\u{60}") {
                index = s.index(after: close)
                continue
            }
            guard s[index] == marker else {
                s.formIndex(after: &index)
                continue
            }

            let end = s[index...].firstIndex { $0 != marker } ?? s.endIndex
            let run = s.distance(from: index, to: end)
            let boundary = marker != "_" || count == 2 || end == s.endIndex || !isWord(s[end])
            if index > start, boundary, (count == 1 ? run % 2 == 1 : run >= count) {
                return s.index(end, offsetBy: -count)..<end
            }
            index = end
        }
        return nil
    }

    private static func isWord(_ character: Character) -> Bool {
        character.isLetter || character.isNumber || character == "_"
    }

    private static func link(
        _ label: String, url: URL, attrs: [NSAttributedString.Key: Any]
    ) -> NSAttributedString {
        var linkAttrs = attrs
        linkAttrs[.link] = url
        linkAttrs[.foregroundColor] = Theme.link
        linkAttrs[.underlineStyle] = NSUnderlineStyle.single.rawValue
        return NSAttributedString(string: label, attributes: linkAttrs)
    }
}
