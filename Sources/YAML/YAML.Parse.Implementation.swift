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
            try parse(.blockNode(parent: -1, depth: 0, collections: collections, compact: false))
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
    /// A step of the block and flow grammar.
    ///
    /// A nested node is parsed from a stack of steps kept on the heap, not by recursion on the
    /// call stack, so how deep the input may nest is bounded by `YAML.Limits.depth` alone and
    /// not by the stack of the thread that parses.
    enum Step {
        case blockNode(parent: Int, depth: Int, collections: Bool, compact: Bool)
        case blockNodeEnd(Block.Node)
        case blockContent(parent: Int, depth: Int, compact: Bool)
        case blockValue(indent: Int, depth: Int)
        case blockSequence(indent: Int, depth: Int)
        case blockEntry(indent: Int, depth: Int)
        case blockEntryEnd(indent: Int, depth: Int)
        case blockMapping(indent: Int, depth: Int)
        case blockPair(indent: Int, depth: Int)
        case blockPairEnd(indent: Int, depth: Int)
        case blockKeyEnd(indent: Int, depth: Int, line: Int)
        case anchor(YAML.Serialization.Anchor, index: Int, start: Lexer.Position)
        case inline(parent: Int, depth: Int)
        case inlineContent(parent: Int, depth: Int)
        case flowNode(depth: Int)
        case flowNodeEnd
        case flowValue(depth: Int, closing: Character)
        case flowSequence(depth: Int)
        case flowItem(depth: Int)
        case flowItemEnd(depth: Int, index: Int, start: Lexer.Position, line: Int)
        case flowPairEnd(depth: Int)
        case flowSequenceNext(depth: Int)
        case flowMapping(depth: Int)
        case flowEntry(depth: Int)
        case flowEntryValue(depth: Int)
        case flowMappingNext(depth: Int)
    }

    enum Block {
        /// What a block node keeps while its inline content is parsed.
        struct Node {
            let parent: Int
            let depth: Int
            let collections: Bool
            let anchor: YAML.Serialization.Anchor?
            let index: Int
            let start: Lexer.Position
            let line: Int
            let indent: Int
            let tabbed: Bool
        }
    }
}

extension YAML.Parse.Implementation {
    mutating func parse(_ first: Step) throws(YAML.Parse.Error) {
        var steps: [Step] = [first]
        while let step = steps.popLast() {
            try perform(step, steps: &steps)
        }
    }

    private mutating func perform(_ step: Step, steps: inout [Step]) throws(YAML.Parse.Error) {
        switch step {
        case .blockNode(let parent, let depth, let collections, let compact):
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
                    steps.append(.anchor(name, index: index, start: start))
                    steps.append(.blockContent(parent: parent, depth: depth + 1, compact: compact))
                    return
                }
                anchor = name
            }
            switch peek() {
            case "-" where isSeparator(at: 1):
                guard collections, anchor == nil else { throw unexpected() }
                guard !tabbed else { throw .tabIndentation(start) }
                steps.append(.blockSequence(indent: indent, depth: depth))

            case "|", ">":
                try parseBlockScalar(parent: parent)
                if let anchor { try apply(anchor, at: index, start: start) }

            default:
                floor = parent
                steps.append(
                    .blockNodeEnd(
                        .init(
                            parent: parent,
                            depth: depth,
                            collections: collections,
                            anchor: anchor,
                            index: index,
                            start: start,
                            line: line,
                            indent: indent,
                            tabbed: tabbed
                        )
                    )
                )
                steps.append(.inlineContent(parent: parent, depth: depth))
            }

        case .blockNodeEnd(let node):
            if let anchor = node.anchor { try apply(anchor, at: node.index, start: node.start) }
            skipInline()
            guard peek() == ":" && isSeparator(at: 1) else { return }
            guard node.collections, cursor.line == node.line else { throw unexpected() }
            guard !node.tabbed else { throw .tabIndentation(node.start) }
            try insert(
                .mappingStart(anchor: nil, tag: .nonSpecific, style: .block, mark: node.start),
                at: node.index
            )
            steps.append(.blockMapping(indent: node.indent, depth: node.depth))

        case .blockContent(let parent, let depth, let compact):
            guard UInt(depth) <= limits.depth else { throw .depthLimit }
            let end = mark()
            try nextLine()
            if isAtEnd || isBoundary || indentation < parent {
                try appendEmpty(end)
            } else if indentation > parent {
                steps.append(.blockNode(parent: parent, depth: depth, collections: true, compact: compact))
            } else if compact && peek() == "-" && isSeparator(at: 1) {
                guard !isTabbed else { throw .tabIndentation(mark()) }
                steps.append(.blockSequence(indent: parent, depth: depth))
            } else {
                try appendEmpty(end)
            }

        case .blockValue(let indent, let depth):
            skipInline()
            if isAtLineEnd {
                steps.append(.blockContent(parent: indent, depth: depth, compact: true))
            } else {
                steps.append(.blockNode(parent: indent, depth: depth, collections: false, compact: true))
            }

        case .blockSequence(let indent, let depth):
            try append(
                .sequenceStart(anchor: nil, tag: .nonSpecific, style: .block, mark: mark())
            )
            steps.append(.blockEntry(indent: indent, depth: depth))

        case .blockEntry(let indent, let depth):
            advance()
            skipInline()
            steps.append(.blockEntryEnd(indent: indent, depth: depth))
            if isAtLineEnd {
                steps.append(.blockContent(parent: indent, depth: depth + 1, compact: false))
            } else {
                steps.append(.blockNode(parent: indent, depth: depth + 1, collections: true, compact: false))
            }

        case .blockEntryEnd(let indent, let depth):
            try nextEntry()
            guard !isAtEnd, cursor.column >= indent else {
                try append(.sequenceEnd(mark()))
                return
            }
            guard cursor.column == indent else { throw .invalidIndentation(mark()) }
            guard peek() == "-" && isSeparator(at: 1) else {
                try append(.sequenceEnd(mark()))
                return
            }
            steps.append(.blockEntry(indent: indent, depth: depth))

        case .blockMapping(let indent, let depth):
            guard UInt(depth + 1) <= limits.depth else { throw .depthLimit }
            steps.append(.blockPair(indent: indent, depth: depth))

        case .blockPair(let indent, let depth):
            advance()
            steps.append(.blockPairEnd(indent: indent, depth: depth))
            steps.append(.blockValue(indent: indent, depth: depth + 1))

        case .blockPairEnd(let indent, let depth):
            try nextEntry()
            guard !isAtEnd, cursor.column >= indent, !isBoundary else {
                try append(.mappingEnd(mark()))
                return
            }
            guard cursor.column == indent else { throw .invalidIndentation(mark()) }
            floor = indent
            steps.append(.blockKeyEnd(indent: indent, depth: depth, line: cursor.line))
            steps.append(.inline(parent: indent, depth: depth + 1))

        case .blockKeyEnd(let indent, let depth, let line):
            skipInline()
            guard peek() == ":" && isSeparator(at: 1), cursor.line == line else {
                throw unexpected()
            }
            steps.append(.blockPair(indent: indent, depth: depth))

        case .anchor(let anchor, let index, let start):
            try apply(anchor, at: index, start: start)

        case .inline(let parent, let depth):
            guard UInt(depth) <= limits.depth else { throw .depthLimit }
            guard peek() == "&" else {
                steps.append(.inlineContent(parent: parent, depth: depth))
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
            steps.append(.anchor(anchor, index: index, start: start))
            steps.append(.inlineContent(parent: parent, depth: depth))

        case .inlineContent(let parent, let depth):
            guard let character = peek() else { throw .unexpectedEnd(mark()) }
            switch character {
            case "[": steps.append(.flowSequence(depth: depth))
            case "{": steps.append(.flowMapping(depth: depth))
            case "\"", "'": try parseQuoted()
            case "*": try parseAlias()
            case "!": throw .unsupported(.tag, mark())
            case ":" where isPlainEnd(at: 1): try appendEmpty(mark())
            case "&", ",", "]", "}", "#", "%", "@", "`", "|", ">": throw unexpected()
            default: try parsePlain(parent: parent)
            }

        case .flowNode(let depth):
            try skipFlow()
            steps.append(.flowNodeEnd)
            steps.append(.inline(parent: floor, depth: depth))

        case .flowNodeEnd:
            try skipFlow()

        case .flowValue(let depth, let closing):
            guard consume(":") else {
                try appendEmpty(mark())
                return
            }
            try skipFlow()
            if peek() == "," || peek() == closing {
                try appendEmpty(mark())
            } else {
                steps.append(.flowNode(depth: depth))
            }

        case .flowSequence(let depth):
            try append(
                .sequenceStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: mark())
            )
            advance()
            flow += 1
            steps.append(.flowItem(depth: depth))

        case .flowItem(let depth):
            try skipFlow()
            if consume("]") {
                flow -= 1
                try append(.sequenceEnd(mark()))
                return
            }
            let index = output.count
            let start = mark()
            try skipFlow()
            steps.append(.flowItemEnd(depth: depth, index: index, start: start, line: cursor.line))
            steps.append(.inline(parent: floor, depth: depth + 1))

        case .flowItemEnd(let depth, let index, let start, let line):
            skipInline()
            if peek() == ":" && cursor.line == line {
                try insert(
                    .mappingStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: start),
                    at: index
                )
                steps.append(.flowPairEnd(depth: depth))
                steps.append(.flowValue(depth: depth + 2, closing: "]"))
            } else {
                steps.append(.flowSequenceNext(depth: depth))
            }

        case .flowPairEnd(let depth):
            try append(.mappingEnd(mark()))
            steps.append(.flowSequenceNext(depth: depth))

        case .flowSequenceNext(let depth):
            try skipFlow()
            if consume("]") {
                flow -= 1
                try append(.sequenceEnd(mark()))
                return
            }
            guard consume(",") else { throw unexpected() }
            steps.append(.flowItem(depth: depth))

        case .flowMapping(let depth):
            try append(
                .mappingStart(anchor: nil, tag: .nonSpecific, style: .flow, mark: mark())
            )
            advance()
            flow += 1
            steps.append(.flowEntry(depth: depth))

        case .flowEntry(let depth):
            try skipFlow()
            if consume("}") {
                flow -= 1
                try append(.mappingEnd(mark()))
                return
            }
            steps.append(.flowEntryValue(depth: depth))
            steps.append(.flowNode(depth: depth + 1))

        case .flowEntryValue(let depth):
            steps.append(.flowMappingNext(depth: depth))
            steps.append(.flowValue(depth: depth + 1, closing: "}"))

        case .flowMappingNext(let depth):
            try skipFlow()
            if consume("}") {
                flow -= 1
                try append(.mappingEnd(mark()))
                return
            }
            guard consume(",") else { throw unexpected() }
            steps.append(.flowEntry(depth: depth))
        }
    }
}

extension YAML.Parse.Implementation {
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
