extension YAML.Parse.Implementation {
    mutating func parseProperties(
        next: (inout Self) throws(YAML.Parse.Error) -> Void
    ) throws(YAML.Parse.Error) -> Properties {
        var properties = Properties()
        while let scalar = peek() {
            if scalar == "&", properties.anchor == nil {
                advance()
                properties.anchor = .init(try parseName())
            } else if scalar == "!", properties.tag == nil {
                properties.tag = try parseTag()
            } else {
                break
            }
            guard isPlainEnd(at: 0) && peek() != "[" && peek() != "{" || isNameEnd else { throw unexpected() }
            try next(&self)
        }
        return properties
    }

    mutating func parseName() throws(YAML.Parse.Error) -> String {
        var name = String.UnicodeScalarView()
        while let scalar = peek(), !isSeparator(at: 0), !Self.isFlowIndicator(scalar),
            options.anchor == .text || Self.isWord(scalar) || scalar == "_"
        {
            name.append(try take(scalar))
        }
        guard !name.isEmpty else { throw unexpected() }
        return String(name)
    }

    var isNameEnd: Bool {
        guard options.anchor == .word, let last = peek(-1), Self.isWord(last) || last == "_" else { return false }
        return peek() == ":" || peek() == "?"
    }

    private mutating func parseTag() throws(YAML.Parse.Error) -> Properties.Tag {
        let start = mark
        advance()
        if consume("<") {
            let text = scan(Self.isURI)
            guard consume(">") else { throw unexpected() }
            switch options.verbatim {
            case .tag:
                guard Self.isTag(text) else { throw .invalidTag(start) }
                return .named(.init(text))

            case .text:
                guard !text.isEmpty, let decoded = Self.decoded(text) else { throw .invalidTag(start) }
                return .named(.init(decoded))
            }
        }
        var handle = "!"
        var suffix = scan(Self.isWord)
        if consume("!") {
            handle += suffix + "!"
            suffix = ""
        }
        suffix += scan(Self.isTagCharacter)
        if suffix.isEmpty {
            guard handle == "!" else { throw unexpected() }
            return .kind
        }
        guard let prefix = handles[handle] ?? Self.prefix(handle) else { throw .undefinedHandle(handle, start) }
        guard let decoded = Self.decoded(suffix) else { throw .invalidTag(start) }
        return .named(.init(prefix + decoded))
    }

    mutating func parseHandle() throws(YAML.Parse.Error) -> (handle: String, prefix: String) {
        skipInline()
        guard consume("!") else { throw unexpected() }
        var handle = "!" + scan(Self.isWord)
        if consume("!") {
            handle += "!"
        } else if handle != "!" {
            throw unexpected()
        }
        guard isSeparator(at: 0) else { throw unexpected() }
        skipInline()
        guard let first = peek(), first == "!" || Self.isTagCharacter(first) else {
            throw unexpected()
        }
        let start = mark
        let prefix = scan(Self.isURI)
        guard isSeparator(at: 0) else { throw unexpected() }
        guard let decoded = Self.decoded(prefix) else { throw .invalidTag(start) }
        return (handle, decoded)
    }

    private mutating func scan(_ isMember: (Unicode.Scalar) -> Bool) -> String {
        var text = String.UnicodeScalarView()
        while let scalar = peek(), isMember(scalar) {
            text.append(scalar)
            advance()
        }
        return String(text)
    }

    static func prefix(_ handle: String) -> String? {
        switch handle {
        case "!": "!"

        case "!!": YAML.Tag.repository

        default: nil
        }
    }

    static func isWord(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "a"..."z", "A"..."Z", "0"..."9", "-": true

        default: false
        }
    }

    static func isURI(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "%", "#", ";", "/", "?", ":", "@", "&", "=", "+", "$", ",", "_", ".", "!", "~", "*",
            "'", "(", ")", "[", "]":
            true

        default: isWord(scalar)
        }
    }

    static func isTagCharacter(_ scalar: Unicode.Scalar) -> Bool {
        isURI(scalar) && scalar != "!" && !isFlowIndicator(scalar)
    }

    static func isTag(_ text: String) -> Bool {
        if text.utf8.first == UInt8(ascii: "!") { return text.utf8.count > 1 }
        guard let end = text.utf8.firstIndex(of: UInt8(ascii: ":")) else { return false }
        let scheme = text.utf8[..<end].map { Unicode.Scalar($0) }
        guard let first = scheme.first, first.properties.isAlphabetic else { return false }
        return scheme.allSatisfy { isWord($0) || $0 == "+" || $0 == "." }
    }

    static func isVerbatim(_ text: String) -> Bool {
        isTag(text) && text.utf8.allSatisfy { isURI(Unicode.Scalar($0)) }
    }

    static func digit(_ scalar: Unicode.Scalar) -> UInt8? {
        let value = scalar.value
        return value >= 0x30 && value <= 0x39 ? UInt8(value - 0x30) : nil
    }

    private static func hexadecimal(_ octet: UInt8) -> UInt8? {
        guard let value = Character(Unicode.Scalar(octet)).hexDigitValue else { return nil }
        return UInt8(value)
    }

    private static func decoded(_ text: String) -> String? {
        guard text.utf8.contains(UInt8(ascii: "%")) else { return text }
        var octets: [UInt8] = []
        var rest = ArraySlice(text.utf8)
        while let octet = rest.popFirst() {
            guard octet == UInt8(ascii: "%") else {
                octets.append(octet)
                continue
            }
            guard let high = rest.popFirst().flatMap(hexadecimal), let low = rest.popFirst().flatMap(hexadecimal)
            else { return nil }
            octets.append(high << 4 | low)
        }
        return String(validating: octets, as: UTF8.self)
    }
}
