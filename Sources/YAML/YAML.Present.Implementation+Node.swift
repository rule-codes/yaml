extension YAML.Present.Implementation {
    mutating func presentNode(_ place: Place) throws(YAML.Present.Error) {
        guard UInt(place.depth) <= limits.depth else { throw .depthLimit }
        switch try event() {
        case .alias(let anchor, _):
            guard anchors.contains(anchor) else { throw .undefinedAnchor(anchor) }
            writer.write("*" + anchor.name)

        case .scalar(let content, let anchor, let tag, let style, _):
            try presentScalar(content, anchor: anchor, tag: tag, style: style, place)

        case .sequenceStart(let anchor, let tag, let style, _):
            let isFlow = try isFlow(style, place)
            try presentProperties(anchor, tag)
            position += 1
            if isFlow {
                try presentFlowSequence(place)
            } else {
                let indent = startBlock(place, isNamed: anchor != nil || tag != .nonSpecific)
                try presentSequence(at: indent, depth: place.depth + 1)
            }

        case .mappingStart(let anchor, let tag, let style, _):
            let isFlow = try isFlow(style, place)
            try presentProperties(anchor, tag)
            position += 1
            if isFlow {
                try presentFlowMapping(place)
            } else {
                let indent = startBlock(place, isNamed: anchor != nil || tag != .nonSpecific)
                try presentMapping(at: indent, depth: place.depth + 1)
            }

        default:
            throw unexpected
        }
        position += 1
    }

    func indentation(in place: Place) -> Int { max(place.parent, 0) + Int(options.indentation) }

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
        let indent =
            if place.parent < 0 { 0 } else if isInline { place.parent + 2 } else { indentation(in: place) }
        if !isInline { writer.startLine(at: indent) }
        return indent
    }

    private mutating func presentSequence(
        at indent: Int,
        depth: Int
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
        depth: Int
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
        let column = writer.column
        var output = String.UnicodeScalarView()
        swap(&output, &writer.output)
        writer.isOneLine = true
        var place = place
        place.isKey = true
        try presentNode(place)
        writer.isOneLine = false
        swap(&output, &writer.output)
        if writer.column - column < Self.reach {
            if case .alias = events[start] { writer.isSpaced = true }
            writer.output.append(contentsOf: output)
            return true
        }
        writer.column = column
        writer.isSpaced = false
        position = start
        return false
    }

    private static let reach = 1024

    private func isImplicit() throws(YAML.Present.Error) -> Bool {
        var depth = 0
        var length = 0
        var index = 0
        repeat {
            switch try event(after: index) {
            case .scalar(let content, _, _, let style, _):
                let chosen = YAML.Present.Scalar(content).style(style, isFlow: depth > 0, isKey: true)
                if chosen == .literal || chosen == .folded { return false }
                if chosen != .doubleQuoted, content.utf8.contains(UInt8(ascii: "\n")) { return false }
                length += content.utf8.count

            case .sequenceStart(_, _, let style, _), .mappingStart(_, _, let style, _):
                if depth == 0, style == .block, try !isEnd(after: index + 1) { return false }
                depth += 1

            case .sequenceEnd, .mappingEnd:
                depth -= 1

            default:
                break
            }
            index += 1
            length += 1
            if length > Self.reach { return false }
        } while depth > 0
        return true
    }
}

extension YAML.Present.Implementation {
    private mutating func presentFlowSequence(_ place: Place) throws(YAML.Present.Error) {
        writer.write("[")
        let inner = Place(parent: place.parent, depth: place.depth + 1, isFlow: true, isItem: true)
        var isFirst = true
        while try !isSequenceEnd() {
            if !isFirst { separateFlow(place) }
            isFirst = false
            try presentNode(inner)
        }
        writer.write("]")
    }

    private mutating func presentFlowMapping(_ place: Place) throws(YAML.Present.Error) {
        writer.write("{")
        let inner = Place(parent: place.parent, depth: place.depth + 1, isFlow: true)
        var isFirst = true
        while try !isMappingEnd() {
            if !isFirst { separateFlow(place) }
            isFirst = false
            let key = try event()
            try presentNode(.init(parent: place.parent, depth: inner.depth, isFlow: true, isKey: true))
            if case .alias = key { writer.isSpaced = true }
            writer.indicate(":")
            try presentNode(inner)
        }
        writer.write("}")
    }

    private mutating func separateFlow(_ place: Place) {
        writer.indicate(",")
        if writer.isFull { writer.startLine(at: indentation(in: place)) }
    }
}
