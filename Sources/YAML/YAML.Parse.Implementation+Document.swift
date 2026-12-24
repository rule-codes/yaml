extension YAML.Parse.Implementation {
    mutating func parse() throws(YAML.Parse.Error) -> YAML.Serialization.Stream {
        output.reserveCapacity(8)
        try append(.streamStart(mark))
        while try parseNext() {}
        try append(.streamEnd(mark))
        return .init(events: output)
    }

    mutating func parseNext() throws(YAML.Parse.Error) -> Bool {
        while true {
            try skipPrefix()
            if isMarker(".") {
                advance(3)
                try nextLine()
                isOpen = true
            } else if isAtEnd {
                return false
            } else {
                isOpen = try parseDocument()
                return true
            }
        }
    }

    private mutating func skipPrefix() throws(YAML.Parse.Error) {
        try nextLine()
        while cursor.column == 0, consume("\u{FEFF}") { try nextLine() }
    }

    private mutating func parseDocument() throws(YAML.Parse.Error) -> Bool {
        handles.removeAll()
        let directives = isOpen ? try parseDirectives() : []
        let explicit = isMarker("-")
        guard explicit || directives.isEmpty else { throw unexpected() }
        guard explicit || isOpen else { throw .trailingContent(mark) }
        try append(.documentStart(explicit: explicit, directives: directives, mark: mark))
        if explicit { advance(3) }
        try parse(.block(.init(parent: -1, depth: 0, inline: !explicit, compact: false)))
        try skipPrefix()
        let ended = isMarker(".")
        if ended {
            advance(3)
            try nextLine()
        }
        try append(.documentEnd(explicit: ended, mark: mark))
        return ended
    }

    private mutating func parseDirectives() throws(YAML.Parse.Error)
        -> [YAML.Presentation.Directive]
    {
        var directives: [YAML.Presentation.Directive] = []
        var declared: Set<String> = []
        while cursor.column == 0, peek() == "%" {
            let start = cursor
            advance()
            guard !isSeparator(at: 0) else { throw unexpected() }
            let name = try parseWord()
            let handle: String
            switch name {
            case "YAML":
                handle = name
                directives.append(.version(try parseVersion()))

            case "TAG":
                let prefix: String
                (handle, prefix) = try parseHandle()
                handles[handle] = prefix
                directives.append(.tag(handle: handle, prefix: prefix))

            default:
                var parameters: [String] = []
                skipInline()
                while !isAtLineEnd {
                    parameters.append(try parseWord())
                    skipInline()
                }
                directives.append(.reserved(name: name, parameters: parameters))
                try nextLine()
                continue
            }
            guard declared.insert(handle).inserted else { throw .duplicateDirective(start.mark) }
            try nextLine()
        }
        return directives
    }

    private mutating func parseWord() throws(YAML.Parse.Error) -> String {
        var word = String.UnicodeScalarView()
        while let scalar = peek(), !isSeparator(at: 0) { word.append(try take(scalar)) }
        return String(word)
    }

    private mutating func parseVersion() throws(YAML.Parse.Error) -> YAML.Version {
        skipInline()
        let start = mark
        let major = try parseNumber()
        guard consume(".") else { throw unexpected() }
        let version = YAML.Version(major: major, minor: try parseNumber())
        guard isSeparator(at: 0) else { throw unexpected() }
        guard major == 1 else { throw .unsupportedVersion(version, start) }
        return version
    }

    private mutating func parseNumber() throws(YAML.Parse.Error) -> UInt {
        var number: UInt?
        while let scalar = peek(), ("0"..."9").contains(scalar) {
            let digit = UInt(scalar.value - 0x30)
            let (product, isOverflowing) = (number ?? 0).multipliedReportingOverflow(by: 10)
            let (sum, isExceeding) = product.addingReportingOverflow(digit)
            guard !isOverflowing, !isExceeding else { throw unexpected() }
            number = sum
            advance()
        }
        guard let number else { throw unexpected() }
        return number
    }
}
