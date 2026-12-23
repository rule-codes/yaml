extension YAML.Parse.Implementation {
    mutating func parseFlow(
        _ step: Step,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        try skipFlow()
        switch step {
        case .flowNode(let depth, let optional):
            let isTagged = peek() == "&" || peek() == "!"
            let properties = try parseProperties { parser throws(YAML.Parse.Error) in
                try parser.skipFlow()
            }
            if optional || isTagged, isAtNodeEnd {
                try scalar("", properties, style: .plain, mark: mark)
            } else {
                steps.append(.content(properties, depth: depth))
            }

        case .flowItem(let depth):
            if try closes("]", with: .sequenceEnd(mark)) { return }
            let candidate = Candidate(index: output.count, start: cursor, tabbed: false)
            if isIndicator("?") {
                try append(Self.mapping(.init(), style: .flow, mark: mark))
                advance()
                steps.append(.flowPairValue(depth: depth))
                steps.append(.flowNode(depth: depth + 1, optional: true))
            } else {
                steps.append(.flowItemEnd(candidate, depth: depth))
                steps.append(.flowNode(depth: depth + 1, optional: false))
            }

        case .flowItemEnd(let candidate, let depth):
            guard cursor.line == candidate.start.line, isAtValue else {
                steps.append(.flowSequenceNext(depth: depth))
                return
            }
            try checkKey(candidate)
            try insert(
                Self.mapping(.init(), style: .flow, mark: candidate.start.mark),
                at: candidate.index
            )
            steps.append(.flowPairValue(depth: depth))

        case .flowPairValue(let depth):
            steps.append(.flowPairEnd(depth: depth))
            try parseValue(depth: depth, steps: &steps)

        case .flowPairEnd(let depth):
            try append(.mappingEnd(mark))
            steps.append(.flowSequenceNext(depth: depth))

        case .flowSequenceNext(let depth):
            if try closes("]", with: .sequenceEnd(mark)) { return }
            guard consume(",") else { throw unexpected() }
            steps.append(.flowItem(depth: depth))

        case .flowEntry(let depth):
            if try closes("}", with: .mappingEnd(mark)) { return }
            let isExplicit = isIndicator("?")
            if isExplicit { advance() }
            steps.append(.flowEntryValue(depth: depth))
            steps.append(.flowNode(depth: depth + 1, optional: isExplicit))

        case .flowEntryValue(let depth):
            steps.append(.flowMappingNext(depth: depth))
            try parseValue(depth: depth, steps: &steps)

        case .flowMappingNext(let depth):
            if try closes("}", with: .mappingEnd(mark)) { return }
            guard consume(",") else { throw unexpected() }
            steps.append(.flowEntry(depth: depth))

        default:
            throw unexpected()
        }
    }

    private var isAtValue: Bool { peek() == ":" && (isDelimited || isPlainEnd(at: 1)) }

    private var isAtNodeEnd: Bool {
        guard let scalar = peek() else { return false }
        return scalar == "," || scalar == "]" || scalar == "}" || scalar == ":" && isPlainEnd(at: 1)
    }

    private mutating func parseValue(
        depth: Int,
        steps: inout [Step]
    ) throws(YAML.Parse.Error) {
        if isAtValue {
            advance()
            steps.append(.flowNode(depth: depth + 1, optional: true))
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
