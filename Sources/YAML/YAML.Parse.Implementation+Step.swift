extension YAML.Parse.Implementation {
    mutating func parse(_ first: Step) throws(YAML.Parse.Error) {
        var steps: [Step] = [first]
        while let step = steps.popLast() {
            switch step {
            case .block(let block):
                try parseBlock(block, steps: &steps)

            case .blockEnd(let block, let candidate):
                try endBlock(block, candidate, steps: &steps)

            case .sequenceEntry(let indent, let depth):
                advance()
                steps.append(.sequenceNext(indent: indent, depth: depth))
                steps.append(
                    .block(.init(parent: indent, depth: try deeper(depth), inline: true, compact: false))
                )

            case .sequenceNext(let indent, let depth):
                if try isAtEntry(indent: indent), isIndicator("-") {
                    steps.append(.sequenceEntry(indent: indent, depth: depth))
                } else {
                    try append(.sequenceEnd(mark))
                }

            case .mappingEntry(let indent, let depth):
                try parseEntry(indent: indent, depth: depth, steps: &steps)

            case .mappingKeyEnd(let candidate, let indent, let depth):
                skipInline()
                guard isIndicator(":"), cursor.line == candidate.start.line else {
                    throw unexpected()
                }
                try checkKey(candidate)
                try appendValue(indent: indent, depth: depth, inline: false, steps: &steps)

            case .mappingValue(let indent, let depth):
                if try isAtEntry(indent: indent), isIndicator(":") {
                    try appendValue(indent: indent, depth: depth, inline: true, steps: &steps)
                } else {
                    try scalar("", .init(), style: .plain, mark: mark)
                    steps.append(.mappingNext(indent: indent, depth: depth))
                }

            case .mappingNext(let indent, let depth):
                if try isAtEntry(indent: indent) {
                    steps.append(.mappingEntry(indent: indent, depth: depth))
                } else {
                    try append(.mappingEnd(mark))
                }

            case .content(let properties, let depth):
                try parseContent(properties, depth: depth, steps: &steps)

            case .flow(let flow):
                try parseFlow(flow, steps: &steps)
            }
        }
    }

    private mutating func isAtEntry(indent: Int) throws(YAML.Parse.Error) -> Bool {
        try nextEntry()
        guard !isAtEnd, !isBoundary, cursor.column >= indent else { return false }
        guard cursor.column == indent else { throw .invalidIndentation(mark) }
        return true
    }

    func checkKey(_ candidate: Candidate) throws(YAML.Parse.Error) {
        guard cursor.position - candidate.start.position <= 1024 else {
            throw .keyLimit(candidate.start.mark)
        }
    }

    func deeper(_ depth: UInt) throws(YAML.Parse.Error) -> UInt {
        guard let below = limits.depth(below: depth) else { throw .depthLimit }
        return below
    }

    private mutating func appendValue(
        indent: Int,
        depth: UInt,
        inline: Bool,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        advance()
        steps.append(.mappingNext(indent: indent, depth: depth))
        steps.append(
            .block(.init(parent: indent, depth: try deeper(depth), inline: inline, compact: true))
        )
    }

    private mutating func parseBlock(
        _ block: Block,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        var block = block
        skipInline()
        if isAtLineEnd {
            let end = mark
            try nextLine()
            let isDeeper =
                cursor.indentation > block.parent
                || block.compact && cursor.indentation == block.parent && isIndicator("-")
            guard !isAtEnd, !isBoundary, isDeeper else {
                try scalar("", block.properties, style: .plain, mark: end)
                return
            }
            block.inline = true
        }
        var candidate = Candidate(index: output.count, start: cursor, tabbed: isTabbed)
        candidate.properties = try parseProperties { parser throws(YAML.Parse.Error) in
            parser.skipInline()
        }
        if !candidate.properties.isEmpty, isAtLineEnd {
            guard let joined = block.properties.joined(candidate.properties) else {
                throw unexpected(at: candidate.start)
            }
            block.properties = joined
            steps.append(.block(block))
            return
        }
        switch peek() {
        case "-" where isSeparator(at: 1), "?" where isSeparator(at: 1):
            guard block.inline, candidate.properties.isEmpty else { throw unexpected() }
            guard !candidate.tabbed else { throw .tabIndentation(mark) }
            let indent = cursor.column
            if peek() == "-" {
                try append(Self.sequence(block.properties, style: .block, mark: mark))
                steps.append(.sequenceEntry(indent: indent, depth: block.depth))
            } else {
                try append(Self.mapping(block.properties, style: .block, mark: mark))
                steps.append(.mappingEntry(indent: indent, depth: block.depth))
            }

        case "|", ">":
            guard let joined = block.properties.joined(candidate.properties) else {
                throw unexpected(at: candidate.start)
            }
            try parseBlockScalar(joined, parent: block.parent)

        default:
            floor = block.parent
            steps.append(.blockEnd(block, candidate))
            steps.append(.content(candidate.properties, depth: block.depth))
        }
    }

    private mutating func endBlock(
        _ block: Block,
        _ candidate: Candidate,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        skipInline()
        guard isIndicator(":") else {
            try apply(block.properties, to: candidate)
            return
        }
        guard block.inline, cursor.line == candidate.start.line else { throw unexpected() }
        guard !candidate.tabbed else { throw .tabIndentation(candidate.start.mark) }
        try checkKey(candidate)
        try insert(
            Self.mapping(block.properties, style: .block, mark: candidate.start.mark),
            at: candidate.index
        )
        try appendValue(
            indent: candidate.start.column,
            depth: block.depth,
            inline: false,
            steps: &steps
        )
    }

    private mutating func parseEntry(
        indent: Int,
        depth: UInt,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        if isIndicator("?") {
            advance()
            steps.append(.mappingValue(indent: indent, depth: depth))
            steps.append(
                .block(.init(parent: indent, depth: try deeper(depth), inline: true, compact: true))
            )
            return
        }
        let candidate = Candidate(index: output.count, start: cursor, tabbed: false)
        floor = indent
        let properties = try parseProperties { parser throws(YAML.Parse.Error) in
            parser.skipInline()
        }
        steps.append(.mappingKeyEnd(candidate, indent: indent, depth: depth))
        steps.append(.content(properties, depth: try deeper(depth)))
    }

    private mutating func parseContent(
        _ properties: Properties,
        depth: UInt,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        guard let scalar = peek() else { throw unexpected() }
        switch scalar {
        case "[":
            try append(Self.sequence(properties, style: .flow, mark: mark))
            advance()
            flow += 1
            steps.append(.flow(.item(depth: depth)))

        case "{":
            try append(Self.mapping(properties, style: .flow, mark: mark))
            advance()
            flow += 1
            steps.append(.flow(.entry(depth: depth)))

        case "\"", "'":
            try parseQuoted(scalar, properties)

        case "*":
            guard properties.isEmpty else { throw unexpected() }
            let start = mark
            advance()
            try append(.alias(.init(try parseName()), start))
            guard isPlainEnd(at: 0) || isNameEnd else { throw unexpected() }
            isDelimited = false

        case ":" where isPlainEnd(at: 1):
            try self.scalar("", properties, style: .plain, mark: mark)

        case "-" where isPlainEnd(at: 1), "?" where isPlainEnd(at: 1),
            "&", "!", ",", "]", "}", "#", "%", "@", "`", "|", ">":
            throw unexpected()

        default:
            try parsePlain(properties)
        }
    }
}
