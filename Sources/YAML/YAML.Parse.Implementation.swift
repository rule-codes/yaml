private import Cardinal
internal import Lexer
private import Ordinal
private import Text
internal import YAML_Standard

extension YAML.Parse {
    struct Implementation {
        let characters: [Character]
        let limits: YAML.Limits
        var cursor: Cursor
        var flow: Int
        var floor: Int
        var output: [YAML.Serialization.Event]

        init(source: String, limits: YAML.Limits) {
            characters = Array(source)
            self.limits = limits
            cursor = Cursor()
            flow = 0
            floor = -1
            output = []
        }
    }
}

extension YAML.Parse.Implementation {
    mutating func parse() throws(YAML.Parse.Error) -> YAML.Serialization.Stream {
        try append(.streamStart(mark()))
        if peek() == "\u{FEFF}" { cursor = Cursor(position: 1) }
        try nextLine()
        while isMarker(".") {
            advance(3)
            try nextLine()
        }
        guard !isAtEnd else {
            try append(.streamEnd(mark()))
            return .init(events: output)
        }
        if peek() == "%" && cursor.column == 0 { throw .unsupported(.directive, mark()) }
        let start = mark()
        let explicit = isMarker("-")
        if explicit { advance(3) }
        try append(.documentStart(explicit: explicit, directives: [], mark: start))
        try parseRoot(explicit: explicit)
        try nextLine()
        let end = isMarker(".")
        if end {
            advance(3)
            try nextLine()
        }
        guard isAtEnd else {
            if end || isMarker("-") { throw .unsupported(.document, mark()) }
            throw .trailingContent(mark())
        }
        try append(.documentEnd(explicit: end, mark: mark()))
        try append(.streamEnd(mark()))
        return .init(events: output)
    }

    private mutating func parseRoot(explicit: Bool) throws(YAML.Parse.Error) {
        var collections = true
        if explicit {
            skipInline()
            if isAtLineEnd {
                try nextLine()
            } else {
                collections = false
            }
        }
        if isAtEnd || isMarker("-") || isMarker(".") {
            try appendEmpty(mark())
        } else {
            try parseBlockNode(parent: -1, depth: 0, collections: collections)
        }
    }
}

extension YAML.Parse.Implementation {
    mutating func append(_ event: YAML.Serialization.Event) throws(YAML.Parse.Error) {
        guard UInt(output.count) < limits.events else { throw .eventLimit }
        output.append(event)
    }

    mutating func insert(
        _ event: YAML.Serialization.Event,
        at index: Int
    ) throws(YAML.Parse.Error) {
        guard UInt(output.count) < limits.events else { throw .eventLimit }
        output.insert(event, at: index)
    }

    mutating func appendEmpty(_ mark: Lexer.Position) throws(YAML.Parse.Error) {
        try append(.scalar(content: "", anchor: nil, tag: .nonSpecific, style: .plain, mark: mark))
    }

    mutating func apply(
        _ anchor: YAML.Serialization.Anchor,
        at index: Int,
        start: Lexer.Position
    ) throws(YAML.Parse.Error) {
        guard index < output.count else { throw .unexpectedCharacter("&", start) }
        switch output[index] {
        case .scalar(let content, nil, let tag, let style, let mark):
            output[index] = .scalar(
                content: content,
                anchor: anchor,
                tag: tag,
                style: style,
                mark: mark
            )

        case .sequenceStart(nil, let tag, let style, let mark):
            output[index] = .sequenceStart(anchor: anchor, tag: tag, style: style, mark: mark)

        case .mappingStart(nil, let tag, let style, let mark):
            output[index] = .mappingStart(anchor: anchor, tag: tag, style: style, mark: mark)

        default:
            throw .unexpectedCharacter("&", start)
        }
    }
}

extension YAML.Parse.Implementation {
    var isAtEnd: Bool { cursor.position == characters.count }

    var isAtLineEnd: Bool {
        guard let character = peek() else { return true }
        return Self.isBreak(character) || character == "#"
    }

    var indentation: Int { cursor.indentation }

    var isFirst: Bool { cursor.isFirst }

    var isTabbed: Bool {
        var index = cursor.position
        while index > 0, Self.isBlank(characters[index - 1]) {
            index -= 1
            if characters[index] == "\t" { return true }
        }
        return false
    }

    var isBoundary: Bool { isMarker("-") || isMarker(".") }

    static func isBreak(_ character: Character) -> Bool {
        character == "\n" || character == "\r\n" || character == "\r"
    }

    static func isBlank(_ character: Character) -> Bool {
        character == " " || character == "\t"
    }

    static func isFlowIndicator(_ character: Character) -> Bool {
        character == "," || character == "[" || character == "]" || character == "{"
            || character == "}"
    }

    func peek(_ offset: Int = 0) -> Character? {
        let index = cursor.position + offset
        return index >= 0 && index < characters.count ? characters[index] : nil
    }

    func isSeparator(at offset: Int) -> Bool {
        guard let character = peek(offset) else { return true }
        return Self.isBlank(character) || Self.isBreak(character)
    }

    func isMarker(_ marker: Character) -> Bool {
        cursor.column == 0 && peek() == marker && peek(1) == marker && peek(2) == marker
            && isSeparator(at: 3)
    }

    func mark() -> Lexer.Position {
        .init(
            offset: Text.Position(_unchecked: Ordinal(UInt(cursor.position))),
            location: Text.Location(
                line: Text.Line.Number(UInt(cursor.line + 1)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(cursor.column + 1)))
            )
        )
    }

    func unexpected() -> YAML.Parse.Error {
        peek().map { .unexpectedCharacter($0, mark()) } ?? .unexpectedEnd(mark())
    }

    mutating func advance(_ count: Int = 1) {
        for _ in 0..<count {
            let character = characters[cursor.position]
            cursor.position += 1
            if Self.isBreak(character) {
                cursor = Cursor(position: cursor.position, line: cursor.line + 1)
            } else {
                cursor.column += 1
                cursor.isIndenting = cursor.isIndenting && character == " "
                cursor.isFirst = cursor.isFirst && Self.isBlank(character)
                if cursor.isIndenting { cursor.indentation += 1 }
            }
        }
    }

    mutating func consume(_ character: Character) -> Bool {
        guard peek() == character else { return false }
        advance()
        return true
    }

    mutating func skipInline() {
        while let character = peek(), Self.isBlank(character) { advance() }
    }

    mutating func skipComment() {
        while let character = peek(), !Self.isBreak(character) { advance() }
    }

    mutating func skipLines() {
        while let character = peek() {
            if Self.isBlank(character) || Self.isBreak(character) {
                advance()
            } else if character == "#" && isSeparator(at: -1) {
                skipComment()
            } else {
                return
            }
        }
    }

    mutating func skipFlow() throws(YAML.Parse.Error) {
        skipLines()
        guard !isAtEnd, isFirst else { return }
        guard !isBoundary else { throw unexpected() }
        guard indentation > floor else { throw .invalidIndentation(mark()) }
    }

    mutating func nextLine() throws(YAML.Parse.Error) {
        skipLines()
        guard isAtEnd || isFirst else { throw unexpected() }
    }

    mutating func nextEntry() throws(YAML.Parse.Error) {
        try nextLine()
        guard isAtEnd || !isTabbed else { throw .tabIndentation(mark()) }
    }
}

extension YAML.Parse.Implementation {
    mutating func parseBlockNode(
        parent: Int,
        depth: Int,
        collections: Bool,
        compact: Bool = false
    ) throws(YAML.Parse.Error) {
        guard UInt(depth) <= limits.depth else { throw .depthLimit }
        let tabbed = isTabbed
        let index = output.count
        let start = mark()
        let line = cursor.line
        let indent = cursor.column
        var anchor: YAML.Serialization.Anchor?
        if peek() == "&" {
            advance()
            let name = YAML.Serialization.Anchor(try parseName())
            skipInline()
            if isAtLineEnd {
                try parseBlockContent(parent: parent, depth: depth + 1, compact: compact)
                try apply(name, at: index, start: start)
                return
            }
            anchor = name
        }
        switch peek() {
        case "-" where isSeparator(at: 1):
            guard collections, anchor == nil else { throw unexpected() }
            guard !tabbed else { throw .tabIndentation(start) }
            try parseBlockSequence(indent: indent, depth: depth)

        case "|", ">":
            try parseBlockScalar(parent: parent)
            if let anchor { try apply(anchor, at: index, start: start) }

        default:
            floor = parent
            try parseInlineContent(parent: parent, depth: depth)
            if let anchor { try apply(anchor, at: index, start: start) }
            skipInline()
            guard peek() == ":" && isSeparator(at: 1) else { return }
            guard collections, cursor.line == line else { throw unexpected() }
            guard !tabbed else { throw .tabIndentation(start) }
            try insert(
                .mappingStart(anchor: nil, tag: .nonSpecific, style: .block, mark: start),
                at: index
            )
            try parseBlockMapping(indent: indent, depth: depth)
        }
    }

    private mutating func parseBlockContent(
        parent: Int,
        depth: Int,
        compact: Bool
    ) throws(YAML.Parse.Error) {
        guard UInt(depth) <= limits.depth else { throw .depthLimit }
        let end = mark()
        try nextLine()
        if isAtEnd || isBoundary || indentation < parent {
            try appendEmpty(end)
        } else if indentation > parent {
            try parseBlockNode(parent: parent, depth: depth, collections: true, compact: compact)
        } else if compact && peek() == "-" && isSeparator(at: 1) {
            guard !isTabbed else { throw .tabIndentation(mark()) }
            try parseBlockSequence(indent: parent, depth: depth)
        } else {
            try appendEmpty(end)
        }
    }

    private mutating func parseBlockMapping(
        indent: Int,
        depth: Int
    ) throws(YAML.Parse.Error) {
        guard UInt(depth + 1) <= limits.depth else { throw .depthLimit }
        while true {
            advance()
            try parseBlockValue(indent: indent, depth: depth + 1)
            try nextEntry()
            guard !isAtEnd, cursor.column >= indent, !isBoundary else { break }
            guard cursor.column == indent else { throw .invalidIndentation(mark()) }
            let line = cursor.line
            floor = indent
            try parseInline(parent: indent, depth: depth + 1)
            skipInline()
            guard peek() == ":" && isSeparator(at: 1), cursor.line == line else {
                throw unexpected()
            }
        }
        try append(.mappingEnd(mark()))
    }

    private mutating func parseBlockValue(
        indent: Int,
        depth: Int
    ) throws(YAML.Parse.Error) {
        skipInline()
        if isAtLineEnd {
            try parseBlockContent(parent: indent, depth: depth, compact: true)
        } else {
            try parseBlockNode(parent: indent, depth: depth, collections: false, compact: true)
        }
    }

    private mutating func parseBlockSequence(
        indent: Int,
        depth: Int
    ) throws(YAML.Parse.Error) {
        try append(
            .sequenceStart(anchor: nil, tag: .nonSpecific, style: .block, mark: mark())
        )
        while true {
            advance()
            skipInline()
            if isAtLineEnd {
                try parseBlockContent(parent: indent, depth: depth + 1, compact: false)
            } else {
                try parseBlockNode(parent: indent, depth: depth + 1, collections: true)
            }
            try nextEntry()
            guard !isAtEnd, cursor.column >= indent else { break }
            guard cursor.column == indent else { throw .invalidIndentation(mark()) }
            guard peek() == "-" && isSeparator(at: 1) else { break }
        }
        try append(.sequenceEnd(mark()))
    }
}

extension YAML.Parse.Implementation {
    mutating func parseInline(parent: Int, depth: Int) throws(YAML.Parse.Error) {
        guard UInt(depth) <= limits.depth else { throw .depthLimit }
        guard peek() == "&" else {
            try parseInlineContent(parent: parent, depth: depth)
            return
        }
        let index = output.count
        let start = mark()
        advance()
        let anchor = YAML.Serialization.Anchor(try parseName())
        if flow > 0 {
            try skipFlow()
        } else {
            skipInline()
        }
        try parseInlineContent(parent: parent, depth: depth)
        try apply(anchor, at: index, start: start)
    }

    mutating func parseInlineContent(parent: Int, depth: Int) throws(YAML.Parse.Error) {
        guard let character = peek() else { throw .unexpectedEnd(mark()) }
        switch character {
        case "[": try parseFlowSequence(depth: depth)
        case "{": try parseFlowMapping(depth: depth)
        case "\"", "'": try parseQuoted()
        case "*": try parseAlias()
        case "!": throw .unsupported(.tag, mark())
        case ":" where isPlainEnd(at: 1): try appendEmpty(mark())
        case "&", ",", "]", "}", "#", "%", "@", "`", "|", ">": throw unexpected()
        default: try parsePlain(parent: parent)
        }
    }

    mutating func parseName() throws(YAML.Parse.Error) -> String {
        var name = ""
        while let character = peek(), !isSeparator(at: 0), !Self.isFlowIndicator(character) {
            name.append(character)
            advance()
        }
        guard !name.isEmpty else { throw unexpected() }
        return name
    }

    private mutating func parseAlias() throws(YAML.Parse.Error) {
        let start = mark()
        advance()
        let name = try parseName()
        try append(.alias(.init(name), start))
    }

    private mutating func parseFlowNode(depth: Int) throws(YAML.Parse.Error) {
        try skipFlow()
        try parseInline(parent: floor, depth: depth)
        try skipFlow()
    }

    private mutating func parseFlowValue(
        depth: Int,
        closing: Character
    ) throws(YAML.Parse.Error) {
        guard consume(":") else {
            try appendEmpty(mark())
            return
        }
        try skipFlow()
        if peek() == "," || peek() == closing {
            try appendEmpty(mark())
        } else {
            try parseFlowNode(depth: depth)
        }
    }

    private mutating func parseFlowSequence(depth: Int) throws(YAML.Parse.Error) {
        try append(
            .sequenceStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: mark())
        )
        advance()
        flow += 1
        while true {
            try skipFlow()
            if consume("]") { break }
            let index = output.count
            let start = mark()
            try skipFlow()
            let line = cursor.line
            try parseInline(parent: floor, depth: depth + 1)
            skipInline()
            if peek() == ":" && cursor.line == line {
                try insert(
                    .mappingStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: start),
                    at: index
                )
                try parseFlowValue(depth: depth + 2, closing: "]")
                try append(.mappingEnd(mark()))
            }
            try skipFlow()
            if consume("]") { break }
            guard consume(",") else { throw unexpected() }
        }
        flow -= 1
        try append(.sequenceEnd(mark()))
    }

    private mutating func parseFlowMapping(depth: Int) throws(YAML.Parse.Error) {
        try append(
            .mappingStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: mark())
        )
        advance()
        flow += 1
        while true {
            try skipFlow()
            if consume("}") { break }
            try parseFlowNode(depth: depth + 1)
            try parseFlowValue(depth: depth + 1, closing: "}")
            try skipFlow()
            if consume("}") { break }
            guard consume(",") else { throw unexpected() }
        }
        flow -= 1
        try append(.mappingEnd(mark()))
    }
}

extension YAML.Parse.Implementation {
    mutating func parsePlain(parent: Int) throws(YAML.Parse.Error) {
        let start = mark()
        if let first = peek(), first == "-" || first == "?" || first == ":", isPlainEnd(at: 1) {
            throw first == "?" ? .unsupported(.key, start) : unexpected()
        }
        var content = try scanPlainLine(used: 0)
        var count = content.count
        guard count > 0 else { throw unexpected() }
        while let character = peek(), Self.isBreak(character) {
            let saved = cursor
            var breaks = 0
            while let next = peek(), Self.isBlank(next) || Self.isBreak(next) {
                if Self.isBreak(next) { breaks += 1 }
                advance()
            }
            guard peek() != "#", flow > 0 || (indentation > parent && !isBoundary) else {
                cursor = saved
                break
            }
            let folded = breaks == 1 ? " " : String(repeating: "\n", count: breaks - 1)
            let line = try scanPlainLine(used: count + folded.count)
            guard !line.isEmpty else {
                cursor = saved
                break
            }
            if flow == 0 && peek() == ":" { throw unexpected() }
            content += folded
            content += line
            count += folded.count + line.count
        }
        try append(
            .scalar(content: content, anchor: nil, tag: .nonSpecific, style: .plain, mark: start)
        )
    }

    func isPlainEnd(at offset: Int) -> Bool {
        if isSeparator(at: offset) { return true }
        guard flow > 0, let character = peek(offset) else { return false }
        return Self.isFlowIndicator(character)
    }

    private mutating func scanPlainLine(used: Int) throws(YAML.Parse.Error) -> String {
        var text = ""
        var pending = ""
        var count = used
        while let character = peek(), !Self.isBreak(character) {
            if Self.isBlank(character) {
                pending.append(character)
                advance()
                continue
            }
            if character == "#" && !pending.isEmpty { break }
            if character == ":" && isPlainEnd(at: 1) { break }
            if flow > 0 && Self.isFlowIndicator(character) { break }
            count += pending.count + 1
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
            text += pending
            text.append(character)
            pending = ""
            advance()
        }
        return text
    }

    mutating func parseQuoted() throws(YAML.Parse.Error) {
        let start = mark()
        guard let quote = peek() else { throw .unexpectedEnd(start) }
        advance()
        var content = ""
        var pending = ""
        var count = 0
        while true {
            guard let character = peek() else { throw .unexpectedEnd(mark()) }
            if Self.isBlank(character) {
                pending.append(character)
                advance()
                continue
            }
            var piece = pending
            pending = ""
            if character == quote {
                advance()
                guard quote == "'" && peek() == "'" else {
                    content += piece
                    count += piece.count
                    break
                }
                advance()
                piece.append(quote)
            } else if Self.isBreak(character) {
                piece = try foldQuoted()
            } else if quote == "\"" && character == "\\" {
                advance()
                piece += try parseEscape()
            } else {
                advance()
                piece.append(character)
            }
            content += piece
            count += piece.count
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
        }
        try append(
            .scalar(
                content: content,
                anchor: nil,
                tag: .string,
                style: quote == "\"" ? .doubleQuoted : .singleQuoted,
                mark: start
            )
        )
    }

    private mutating func foldQuoted() throws(YAML.Parse.Error) -> String {
        var breaks = 0
        while let character = peek(), Self.isBlank(character) || Self.isBreak(character) {
            if Self.isBreak(character) { breaks += 1 }
            advance()
        }
        guard !isAtEnd, !isBoundary else { throw unexpected() }
        guard flow > 0 || indentation > floor else { throw .invalidIndentation(mark()) }
        return breaks == 1 ? " " : String(repeating: "\n", count: breaks - 1)
    }

    private mutating func parseEscape() throws(YAML.Parse.Error) -> String {
        guard let character = peek() else { throw .unexpectedEnd(mark()) }
        if Self.isBreak(character) {
            advance()
            skipInline()
            return ""
        }
        let position = mark()
        advance()
        switch character {
        case "0": return "\0"
        case "a": return "\u{07}"
        case "b": return "\u{08}"
        case "t", "\t": return "\t"
        case "n": return "\n"
        case "v": return "\u{0B}"
        case "f": return "\u{0C}"
        case "r": return "\r"
        case "e": return "\u{1B}"
        case " ", "\"", "/", "\\": return String(character)
        case "N": return "\u{85}"
        case "_": return "\u{A0}"
        case "L": return "\u{2028}"
        case "P": return "\u{2029}"
        case "x": return try parseScalarValue(digits: 2)
        case "u": return try parseScalarValue(digits: 4)
        case "U": return try parseScalarValue(digits: 8)
        default: throw .unexpectedCharacter(character, position)
        }
    }

    private mutating func parseScalarValue(digits: Int) throws(YAML.Parse.Error) -> String {
        var value: UInt32 = 0
        for _ in 0..<digits {
            guard let character = peek() else { throw .unexpectedEnd(mark()) }
            guard let digit = character.hexDigitValue else { throw unexpected() }
            value = value << 4 | UInt32(digit)
            advance()
        }
        guard let scalar = Unicode.Scalar(value) else { throw unexpected() }
        return String(Character(scalar))
    }
}

extension YAML.Parse.Implementation {
    mutating func parseBlockScalar(parent: Int) throws(YAML.Parse.Error) {
        let start = mark()
        let literal = peek() == "|"
        advance()
        let header = try parseHeader(parent: parent)
        var indent = header.indent
        var lines: [String] = []
        var count = 0
        var deepest = 0
        var terminated = true
        while !isAtEnd {
            let saved = cursor
            while peek() == " " && cursor.column < (indent ?? Int.max) { advance() }
            if let character = peek(), !Self.isBreak(character) {
                let width = indent ?? cursor.column
                guard cursor.column > parent, cursor.column == width, !isBoundary
                else {
                    if indent == nil && character == "\t" { throw .tabIndentation(mark()) }
                    cursor = saved
                    break
                }
                guard width >= deepest else { throw .invalidIndentation(mark()) }
                indent = width
            } else {
                deepest = max(deepest, cursor.column)
                if isAtEnd { break }
            }
            var text = ""
            while let character = peek(), !Self.isBreak(character) {
                text.append(character)
                count += 1
                advance()
            }
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
            lines.append(text)
            terminated = !isAtEnd
            if terminated { advance() }
        }
        var trailing = 0
        while lines.last?.isEmpty == true {
            lines.removeLast()
            trailing += 1
        }
        if !lines.isEmpty && (trailing > 0 || terminated) { trailing += 1 }
        var content = literal ? lines.joined(separator: "\n") : Self.fold(lines)
        if header.chomping == "+" {
            content += String(repeating: "\n", count: trailing)
        } else if header.chomping == nil && !lines.isEmpty && trailing > 0 {
            content.append("\n")
        }
        guard UInt(content.count) <= limits.scalarLength else { throw .scalarLimit }
        try append(
            .scalar(
                content: content,
                anchor: nil,
                tag: .string,
                style: literal ? .literal : .folded,
                mark: start
            )
        )
    }

    private mutating func parseHeader(
        parent: Int
    ) throws(YAML.Parse.Error) -> (indent: Int?, chomping: Character?) {
        var indent: Int?
        var chomping: Character?
        for _ in 0..<2 {
            guard let character = peek() else { break }
            if (character == "+" || character == "-") && chomping == nil {
                chomping = character
            } else if character.isASCII, let digit = character.wholeNumberValue, digit > 0,
                indent == nil
            {
                indent = max(parent, 0) + digit
            } else {
                break
            }
            advance()
        }
        let separated = isSeparator(at: 0)
        skipInline()
        if separated && peek() == "#" { skipComment() }
        guard let character = peek() else { return (indent, chomping) }
        guard Self.isBreak(character) else { throw unexpected() }
        advance()
        return (indent, chomping)
    }

    private static func fold(_ lines: [String]) -> String {
        var content = ""
        var breaks = 0
        var spaced = true
        for line in lines {
            guard let first = line.first else {
                breaks += 1
                continue
            }
            let more = isBlank(first)
            if spaced || more {
                content += String(repeating: "\n", count: breaks)
            } else {
                content += breaks == 1 ? " " : String(repeating: "\n", count: breaks - 1)
            }
            content += line
            spaced = more
            breaks = 1
        }
        return content
    }
}
