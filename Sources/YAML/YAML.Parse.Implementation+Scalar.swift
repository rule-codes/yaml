extension YAML.Parse.Implementation {
    mutating func parsePlain(_ properties: Properties) throws(YAML.Parse.Error) {
        let start = mark
        var content = String.UnicodeScalarView()
        var count = 0
        try scanPlain(into: &content, folding: .init(), count: &count)
        while let scalar = peek(), Self.isBreak(scalar) {
            let saved = cursor
            let folded = skipBreaks()
            guard !isAtEnd, peek() != "#", !isBoundary, flow > 0 && isContinuation || cursor.indentation > floor,
                try scanPlain(into: &content, folding: folded, count: &count)
            else {
                cursor = saved
                break
            }
        }
        try self.scalar(String(content), properties, style: .plain, mark: start)
    }

    @discardableResult
    private mutating func scanPlain(
        into content: inout String.UnicodeScalarView,
        folding folded: String.UnicodeScalarView,
        count: inout Int
    ) throws(YAML.Parse.Error) -> Bool {
        var pending = folded
        var isEmpty = true
        while let scalar = peek(), !Self.isBreak(scalar) {
            if Self.isBlank(scalar) {
                pending.append(scalar)
                advance()
                continue
            }
            if scalar == "#" && isSeparator(at: -1) { break }
            if scalar == ":" && isPlainEnd(at: 1) { break }
            if flow > 0 && Self.isFlowIndicator(scalar) { break }
            count += pending.count + 1
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
            content.append(contentsOf: pending)
            content.append(try take(scalar))
            pending.removeAll(keepingCapacity: true)
            isEmpty = false
        }
        return !isEmpty
    }

    private mutating func skipBreaks() -> String.UnicodeScalarView {
        var breaks = 0
        while let scalar = peek(), Self.isBlank(scalar) || Self.isBreak(scalar) {
            if Self.isBreak(scalar) { breaks += 1 }
            advance()
        }
        var folded = String.UnicodeScalarView()
        if breaks == 1 {
            folded.append(" ")
        } else {
            folded.append(contentsOf: repeatElement("\n", count: breaks - 1))
        }
        return folded
    }
}

extension YAML.Parse.Implementation {
    mutating func parseQuoted(
        _ quote: Unicode.Scalar,
        _ properties: Properties
    ) throws(YAML.Parse.Error) {
        let start = mark
        advance()
        var content = String.UnicodeScalarView()
        var pending = String.UnicodeScalarView()
        var count = 0
        while true {
            guard let scalar = peek() else { throw .unexpectedEnd(mark) }
            if Self.isBlank(scalar) {
                pending.append(scalar)
                advance()
                continue
            }
            var piece = pending
            pending.removeAll()
            if Self.isBreak(scalar) {
                piece = skipBreaks()
                try checkContinuation()
            } else {
                guard scalar.value >= 0x20 else { throw unexpected() }
                advance()
                if scalar == quote, quote == "\"" || !consume("'") {
                    content.append(contentsOf: piece)
                    count += piece.count
                    break
                }
                if scalar == "\\", quote == "\"" {
                    piece.append(contentsOf: try parseEscape())
                } else {
                    piece.append(scalar)
                }
            }
            content.append(contentsOf: piece)
            count += piece.count
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
        }
        guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
        try self.scalar(
            String(content),
            properties,
            style: quote == "\"" ? .doubleQuoted : .singleQuoted,
            mark: start
        )
    }

    private func checkContinuation() throws(YAML.Parse.Error) {
        guard !isAtEnd, !isBoundary else { throw unexpected() }
        guard isContinuation else { throw .invalidIndentation(mark) }
    }

    private mutating func parseEscape() throws(YAML.Parse.Error) -> [Unicode.Scalar] {
        guard let scalar = peek() else { throw .unexpectedEnd(mark) }
        if Self.isBreak(scalar) {
            advance()
            skipInline()
            guard let next = peek(), Self.isBreak(next) else {
                try checkContinuation()
                return []
            }
            advance()
            var breaks = 1
            while let next = peek(), Self.isBlank(next) || Self.isBreak(next) {
                if Self.isBreak(next) { breaks += 1 }
                advance()
            }
            try checkContinuation()
            return Array(repeating: "\n", count: breaks)
        }
        let start = cursor
        advance()
        switch scalar {
        case "0": return ["\0"]
        case "a": return ["\u{07}"]
        case "b": return ["\u{08}"]
        case "t", "\t": return ["\t"]
        case "n": return ["\n"]
        case "v": return ["\u{0B}"]
        case "f": return ["\u{0C}"]
        case "r": return ["\r"]
        case "e": return ["\u{1B}"]
        case " ", "\"", "/", "\\": return [scalar]
        case "N": return ["\u{85}"]
        case "_": return ["\u{A0}"]
        case "L": return ["\u{2028}"]
        case "P": return ["\u{2029}"]
        case "x": return try parseCode(digits: 2)
        case "u": return try parseCode(digits: 4)
        case "U": return try parseCode(digits: 8)
        default: throw unexpected(at: start)
        }
    }

    private mutating func parseCode(digits: Int) throws(YAML.Parse.Error) -> [Unicode.Scalar] {
        var value: UInt32 = 0
        for _ in 0..<digits {
            guard let scalar = peek() else { throw .unexpectedEnd(mark) }
            guard scalar.isASCII, let digit = Character(scalar).hexDigitValue else {
                throw unexpected()
            }
            value = value << 4 | UInt32(digit)
            advance()
        }
        guard let scalar = Unicode.Scalar(value) else { throw unexpected() }
        return [scalar]
    }
}

extension YAML.Parse.Implementation {
    mutating func parseBlockScalar(
        _ properties: Properties,
        parent: Int
    ) throws(YAML.Parse.Error) {
        let start = mark
        let literal = peek() == "|"
        advance()
        let header = try parseHeader(parent: parent)
        var indent = header.indent
        var lines: [String.UnicodeScalarView] = []
        var count = 0
        var deepest = 0
        var isTerminated = true
        while !isAtEnd {
            let saved = cursor
            while peek() == " " && cursor.column < (indent ?? Int.max) { advance() }
            if let scalar = peek(), !Self.isBreak(scalar) {
                let width = indent ?? cursor.column
                guard cursor.column > parent, cursor.column == width, !isBoundary else {
                    if indent == nil && scalar == "\t" { throw .tabIndentation(mark) }
                    cursor = saved
                    break
                }
                guard width >= deepest else { throw .invalidIndentation(mark) }
                indent = width
            } else {
                deepest = max(deepest, cursor.column)
                if isAtEnd { break }
            }
            var text = String.UnicodeScalarView()
            while let scalar = peek(), !Self.isBreak(scalar) {
                text.append(try take(scalar))
                count += 1
            }
            guard UInt(count) <= limits.scalarLength else { throw .scalarLimit }
            lines.append(text)
            isTerminated = !isAtEnd
            if isTerminated { advance() }
        }
        var trailing = 0
        while lines.last?.isEmpty == true {
            lines.removeLast()
            trailing += 1
        }
        if !lines.isEmpty && (trailing > 0 || isTerminated) { trailing += 1 }
        var content = literal ? Self.joined(lines) : Self.folded(lines)
        if header.chomping == "+" {
            content.append(contentsOf: repeatElement("\n", count: trailing))
        } else if header.chomping == nil && !lines.isEmpty && trailing > 0 {
            content.append("\n")
        }
        guard UInt(content.count) <= limits.scalarLength else { throw .scalarLimit }
        try self.scalar(
            String(content),
            properties,
            style: literal ? .literal : .folded,
            mark: start
        )
    }

    private mutating func parseHeader(
        parent: Int
    ) throws(YAML.Parse.Error) -> (indent: Int?, chomping: Unicode.Scalar?) {
        var indent: Int?
        var chomping: Unicode.Scalar?
        while let scalar = peek() {
            if scalar == "+" || scalar == "-", chomping == nil {
                chomping = scalar
            } else if ("1"..."9").contains(scalar), indent == nil {
                indent = max(parent, 0) + Int(scalar.value - 0x30)
            } else {
                break
            }
            advance()
        }
        guard isSeparator(at: 0) || isComment else { throw unexpected() }
        skipInline()
        guard isAtLineEnd else { throw unexpected() }
        try skipComment()
        if !isAtEnd { advance() }
        return (indent, chomping)
    }

    private static func joined(_ lines: [String.UnicodeScalarView]) -> String.UnicodeScalarView {
        var content = String.UnicodeScalarView()
        for (index, line) in lines.enumerated() {
            if index > 0 { content.append("\n") }
            content.append(contentsOf: line)
        }
        return content
    }

    private static func folded(_ lines: [String.UnicodeScalarView]) -> String.UnicodeScalarView {
        var content = String.UnicodeScalarView()
        var breaks = 0
        var isSpaced = true
        for line in lines {
            guard let first = line.first else {
                breaks += 1
                continue
            }
            let isIndented = isBlank(first)
            if isSpaced || isIndented {
                content.append(contentsOf: repeatElement("\n", count: breaks))
            } else if breaks == 1 {
                content.append(" ")
            } else {
                content.append(contentsOf: repeatElement("\n", count: breaks - 1))
            }
            content.append(contentsOf: line)
            isSpaced = isIndented
            breaks = 1
        }
        return content
    }
}
