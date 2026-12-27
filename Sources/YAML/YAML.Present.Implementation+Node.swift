extension YAML.Present.Implementation {
    mutating func presentNode(_ place: Place) throws(YAML.Present.Error) {
        switch try event() {
        case .alias(let anchor, _):
            guard anchors.contains(anchor) else { throw .undefinedAnchor(anchor) }
            writer.write("*" + anchor.name)

        case .scalar(let content, let anchor, let tag, let style, _):
            try presentScalar(content, anchor: anchor, tag: tag, style: style, place)

        case .sequenceStart(let anchor, let tag, let style, _):
            let isFlow = try isFlow(style, place)
            try presentProperties(anchor, tag)
            step()
            if isFlow {
                try presentFlowSequence(place)
            } else {
                let indent = startBlock(place, isNamed: anchor != nil || tag != .nonSpecific)
                try presentSequence(at: indent, depth: deeper(place))
            }

        case .mappingStart(let anchor, let tag, let style, _):
            let isFlow = try isFlow(style, place)
            try presentProperties(anchor, tag)
            step()
            if isFlow {
                try presentFlowMapping(place)
            } else {
                let indent = startBlock(place, isNamed: anchor != nil || tag != .nonSpecific)
                try presentMapping(at: indent, depth: deeper(place))
            }

        default:
            throw unexpected
        }
        step()
    }

    func deeper(_ place: Place) throws(YAML.Present.Error) -> UInt {
        guard let below = limits.depth(below: place.depth) else { throw .depthLimit }
        return below
    }

    func indentation(in place: Place, by width: Int) -> Int { max(place.parent, 0) + width }

    private func isFlow(
        _ style: YAML.Presentation.Style,
        _ place: Place
    ) throws(YAML.Present.Error) -> Bool {
        guard style == .flow || style == .block else {
            throw .invalidStyle(style, index: position)
        }
        return if style == .flow || place.isFlow { true } else { try isEnd(after: 1) }
    }

    private func isEnd(after count: Int) throws(YAML.Present.Error) -> Bool {
        switch try event(after: count) {
        case .sequenceEnd, .mappingEnd: true

        default: false
        }
    }

    private func isSequenceEnd() throws(YAML.Present.Error) -> Bool {
        if case .sequenceEnd = try event() { true } else { false }
    }

    private func isMappingEnd() throws(YAML.Present.Error) -> Bool {
        if case .mappingEnd = try event() { true } else { false }
    }
}

extension YAML.Present.Implementation {
    private mutating func startBlock(_ place: Place, isNamed: Bool) -> Int {
        let isInline = place.isInline && !isNamed
        let indent = place.parent < 0 ? 0 : indentation(in: place, by: isInline ? 2 : indentation)
        if !isInline { writer.startLine(at: indent) }
        return indent
    }

    private mutating func presentSequence(
        at indent: Int,
        depth: UInt
    ) throws(YAML.Present.Error) {
        var isFirst = true
        while try !isSequenceEnd() {
            if !isFirst { writer.startLine(at: indent) }
            isFirst = false
            writer.indicate("-")
            try presentNode(.init(parent: indent, depth: depth, isInline: true))
        }
    }

    private mutating func presentMapping(
        at indent: Int,
        depth: UInt
    ) throws(YAML.Present.Error) {
        var isFirst = true
        while try !isMappingEnd() {
            if !isFirst { writer.startLine(at: indent) }
            isFirst = false
            var place = Place(parent: indent, depth: depth)
            if try !presentKey(place) {
                place.isInline = true
                writer.indicate("?")
                try presentNode(place)
                writer.startLine(at: indent)
            }
            writer.indicate(":")
            try presentNode(place)
        }
    }

    private mutating func presentKey(_ place: Place) throws(YAML.Present.Error) -> Bool {
        writer.separate()
        guard try isImplicit() else { return false }
        let start = position
        let first = try event()
        var key = YAML.Present.Writer(options)
        key.isOneLine = true
        swap(&key, &writer)
        var place = place
        place.isKey = true
        try presentNode(place)
        swap(&key, &writer)
        if key.column < Self.reach {
            writer.append(key)
            if case .alias = first { writer.isSpaced = true }
            return true
        }
        position = start
        return false
    }

    private static let reach = 1024

    private func isImplicit() throws(YAML.Present.Error) -> Bool {
        var depth = 0
        var room = Self.reach
        var index = 0
        repeat {
            var count = 0
            switch try event(after: index) {
            case .scalar(let content, _, _, let style, _):
                let chosen = YAML.Present.Scalar(content).style(style, isFlow: depth > 0, isKey: true)
                if chosen == .literal || chosen == .folded { return false }
                if chosen != .doubleQuoted, content.utf8.contains(UInt8(ascii: "\n")) { return false }
                count = content.utf8.count

            case .sequenceStart(_, _, let style, _), .mappingStart(_, _, let style, _):
                if depth == 0, style == .block, try !isEnd(after: index + 1) { return false }
                depth += 1

            case .sequenceEnd, .mappingEnd:
                if depth > 0 { depth -= 1 }

            default:
                break
            }
            index += 1
            guard count < room else { return false }
            room -= count + 1
        } while depth > 0
        return true
    }
}

extension YAML.Present.Implementation {
    private mutating func presentFlowSequence(_ place: Place) throws(YAML.Present.Error) {
        writer.write("[")
        var isFirst = true
        while try !isSequenceEnd() {
            if !isFirst { separateFlow(place) }
            isFirst = false
            try presentNode(.init(parent: place.parent, depth: deeper(place), isFlow: true, isItem: true))
        }
        writer.write("]")
    }

    private mutating func presentFlowMapping(_ place: Place) throws(YAML.Present.Error) {
        writer.write("{")
        var isFirst = true
        while try !isMappingEnd() {
            if !isFirst { separateFlow(place) }
            isFirst = false
            let key = try event()
            let depth = try deeper(place)
            try presentNode(.init(parent: place.parent, depth: depth, isFlow: true, isKey: true))
            if case .alias = key { writer.isSpaced = true }
            writer.indicate(":")
            try presentNode(.init(parent: place.parent, depth: depth, isFlow: true))
        }
        writer.write("}")
    }

    private mutating func separateFlow(_ place: Place) {
        writer.indicate(",")
        if writer.isFull { writer.startLine(at: indentation(in: place, by: indentation)) }
    }
}
