internal import Lexer

extension YAML.Parse.Implementation {
    var isAtEnd: Bool { cursor.position == scalars.count }

    var isAtLineEnd: Bool {
        guard let scalar = peek() else { return true }
        return Self.isBreak(scalar) || isComment
    }

    var isComment: Bool {
        peek() == "#" && (options.comment == .adjacent || cursor.isFirst || isSeparator(at: -1))
    }

    var isContinuation: Bool { options.continuation == .anywhere || cursor.indentation > floor }

    var isTabbed: Bool {
        var index = cursor.position
        while index > 0, Self.isBlank(scalars[index - 1]) {
            index -= 1
            if scalars[index] == "\t" { return true }
        }
        return false
    }

    var isBoundary: Bool {
        isMarker("-") || isMarker(".") || cursor.column == 0 && peek() == "\u{FEFF}"
    }

    var mark: Lexer.Position { cursor.mark }

    static func isBreak(_ scalar: Unicode.Scalar) -> Bool { scalar == "\n" || scalar == "\r" }

    static func isBlank(_ scalar: Unicode.Scalar) -> Bool { scalar == " " || scalar == "\t" }

    static func isFlowIndicator(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case ",", "[", "]", "{", "}": true

        default: false
        }
    }

    static func isPrintable(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09, 0x0A, 0x0D, 0x20...0x7E, 0x85, 0xA0...0xFEFE, 0xFF00...0xFFFD,
            0x1_0000...0x10_FFFF:
            true

        default: false
        }
    }

    func peek(_ offset: Int = 0) -> Unicode.Scalar? {
        let index = cursor.position + offset
        return index >= 0 && index < scalars.count ? scalars[index] : nil
    }

    func isSeparator(at offset: Int) -> Bool {
        guard let scalar = peek(offset) else { return true }
        return Self.isBlank(scalar) || Self.isBreak(scalar)
    }

    func isIndicator(_ indicator: Unicode.Scalar) -> Bool {
        peek() == indicator && isSeparator(at: 1)
    }

    func isPlainEnd(at offset: Int) -> Bool {
        if isSeparator(at: offset) { return true }
        guard flow > 0, let scalar = peek(offset) else { return false }
        return Self.isFlowIndicator(scalar)
    }

    func isMarker(_ marker: Unicode.Scalar) -> Bool {
        cursor.column == 0 && peek() == marker && peek(1) == marker && peek(2) == marker
            && isSeparator(at: 3)
    }

    func unexpected() -> YAML.Parse.Error { unexpected(at: cursor) }

    func unexpected(at cursor: Cursor) -> YAML.Parse.Error {
        cursor.position < scalars.count
            ? .unexpectedCharacter(Character(scalars[cursor.position]), cursor.mark)
            : .unexpectedEnd(cursor.mark)
    }
}

extension YAML.Parse.Implementation {
    mutating func advance(_ count: Int = 1) {
        for _ in 0..<count { cursor.advance(in: scalars, encoding) }
    }

    mutating func consume(_ scalar: Unicode.Scalar) -> Bool {
        guard peek() == scalar else { return false }
        advance()
        return true
    }

    mutating func take(_ scalar: Unicode.Scalar) throws(YAML.Parse.Error) -> Unicode.Scalar {
        guard Self.isPrintable(scalar) else { throw unexpected() }
        advance()
        return scalar
    }

    mutating func skipInline() {
        while let scalar = peek(), Self.isBlank(scalar) { advance() }
    }

    mutating func skipComment() throws(YAML.Parse.Error) {
        while let scalar = peek(), !Self.isBreak(scalar) { _ = try take(scalar) }
    }

    mutating func skipLines() throws(YAML.Parse.Error) {
        while let scalar = peek() {
            if Self.isBlank(scalar) || Self.isBreak(scalar) {
                advance()
            } else if isComment {
                try skipComment()
            } else {
                return
            }
        }
    }

    mutating func skipFlow() throws(YAML.Parse.Error) {
        try skipLines()
        guard !isAtEnd, cursor.isFirst else { return }
        guard !isBoundary else { throw unexpected() }
        guard isContinuation else { throw .invalidIndentation(mark) }
    }

    mutating func nextLine() throws(YAML.Parse.Error) {
        try skipLines()
        guard isAtEnd || cursor.isFirst else { throw unexpected() }
    }

    mutating func nextEntry() throws(YAML.Parse.Error) {
        try nextLine()
        guard isAtEnd || !isTabbed else { throw .tabIndentation(mark) }
    }
}
