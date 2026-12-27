extension YAML.Parse.Implementation {
    mutating func parseFlow(
        _ step: Flow,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        try skipFlow()
        switch step {
        case .node(let depth, let optional):
            let isTagged = peek() == "&" || peek() == "!"
            let properties = try parseProperties { parser throws(YAML.Parse.Error) in
                try parser.skipFlow()
            }
            if optional || isTagged, isAtNodeEnd {
                try scalar("", properties, style: .plain, mark: mark)
            } else {
                steps.append(.content(properties, depth: try deeper(depth)))
            }

        case .item(let depth):
            if try closes("]", with: .sequenceEnd(mark)) { return }
            let candidate = Candidate(index: output.count, start: cursor, tabbed: false)
            if isIndicator("?") {
                try append(Self.mapping(.init(), style: .flow, mark: mark))
                advance()
                steps.append(.flow(.pairValue(depth: depth)))
                steps.append(.flow(.node(depth: depth, optional: true)))
            } else {
                steps.append(.flow(.itemEnd(candidate, depth: depth)))
                steps.append(.flow(.node(depth: depth, optional: false)))
            }

        case .itemEnd(let candidate, let depth):
            guard cursor.line == candidate.start.line, isAtValue else {
                steps.append(.flow(.sequenceNext(depth: depth)))
                return
            }
            try checkKey(candidate)
            try insert(
                Self.mapping(.init(), style: .flow, mark: candidate.start.mark),
                at: candidate.index
            )
            steps.append(.flow(.pairValue(depth: depth)))

        case .pairValue(let depth):
            steps.append(.flow(.pairEnd(depth: depth)))
            try parseValue(depth: depth, steps: &steps)

        case .pairEnd(let depth):
            try append(.mappingEnd(mark))
            steps.append(.flow(.sequenceNext(depth: depth)))

        case .sequenceNext(let depth):
            if try closes("]", with: .sequenceEnd(mark)) { return }
            guard consume(",") else { throw unexpected() }
            steps.append(.flow(.item(depth: depth)))

        case .entry(let depth):
            if try closes("}", with: .mappingEnd(mark)) { return }
            let isExplicit = isIndicator("?")
            if isExplicit { advance() }
            steps.append(.flow(.entryValue(depth: depth)))
            steps.append(.flow(.node(depth: depth, optional: isExplicit)))

        case .entryValue(let depth):
            steps.append(.flow(.mappingNext(depth: depth)))
            try parseValue(depth: depth, steps: &steps)

        case .mappingNext(let depth):
            if try closes("}", with: .mappingEnd(mark)) { return }
            guard consume(",") else { throw unexpected() }
            steps.append(.flow(.entry(depth: depth)))
        }
    }

    private var isAtValue: Bool { peek() == ":" && (isDelimited || isPlainEnd(at: 1)) }

    private var isAtNodeEnd: Bool {
        switch peek() {
        case ",", "]", "}": true

        case ":": isPlainEnd(at: 1)

        default: false
        }
    }

    private mutating func parseValue(
        depth: UInt,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        if isAtValue {
            advance()
            steps.append(.flow(.node(depth: depth, optional: true)))
        } else {
            try scalar("", .init(), style: .plain, mark: mark)
        }
    }

    private mutating func closes(
        _ bracket: Unicode.Scalar,
        with event: YAML.Serialization.Event
    ) throws(YAML.Parse.Error) -> Bool {
        guard peek() == bracket else { return false }
        advance()
        flow -= 1
        isDelimited = true
        try append(event)
        return true
    }
}
