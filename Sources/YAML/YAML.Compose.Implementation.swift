extension YAML.Compose {
    struct Implementation {
        private let events: [YAML.Serialization.Event]
        private let schema: Schema
        private let limits: YAML.Limits
        private var position = 0
        private var aliases = 0
        private var anchors: [YAML.Serialization.Anchor: YAML.Representation.Node.Identifier] = [:]
        private var builder = YAML.Representation.Graph.Builder()
        private var count: Int

        init(events: [YAML.Serialization.Event], schema: Schema, limits: YAML.Limits) {
            self.events = events
            self.schema = schema
            self.limits = limits
            count = 0
        }
    }
}

extension YAML.Compose.Implementation {
    mutating func compose() throws(YAML.Compose.Error) -> [YAML.Representation.Graph] {
        guard consumeStreamStart() else { throw .invalidEvent }
        var graphs: [YAML.Representation.Graph] = []
        while consumeDocumentStart() {
            anchors.removeAll()
            builder = YAML.Representation.Graph.Builder()
            let root = try composeNode()
            guard consumeDocumentEnd() else { throw .invalidEvent }
            do throws(YAML.Representation.Graph.Error) {
                graphs.append(try builder.finalize(root: root))
            } catch let error {
                throw .graph(error)
            }
        }
        guard consumeStreamEnd(), position == events.count else { throw .invalidEvent }
        return graphs
    }

    private mutating func composeNode() throws(YAML.Compose.Error)
        -> YAML.Representation.Node.Identifier
    {
        guard position < events.count else { throw .invalidEvent }
        switch events[position] {
        case .scalar(let content, let anchor, let tag, let style, _):
            position += 1
            let identifier = try reserve(anchor: anchor)
            let resolved = resolve(content: content, tag: tag, style: style)
            try define(identifier, node: .init(tag: resolved.tag, kind: .scalar(resolved.content)))
            return identifier

        case .alias(let anchor, _):
            position += 1
            aliases += 1
            guard UInt(aliases) <= limits.aliases else { throw .aliasLimit }
            guard let identifier = anchors[anchor] else { throw .undefinedAnchor(anchor) }
            return identifier

        case .sequenceStart(let anchor, let tag, _, _):
            return try composeSequence(anchor: anchor, tag: tag)

        case .mappingStart(let anchor, let tag, _, _):
            return try composeMapping(anchor: anchor, tag: tag)

        default:
            throw .invalidEvent
        }
    }

    private mutating func composeSequence(
        anchor: YAML.Serialization.Anchor?,
        tag: YAML.Tag
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        position += 1
        let identifier = try reserve(anchor: anchor)
        var children: [YAML.Representation.Node.Identifier] = []
        while position < events.count {
            if case .sequenceEnd = events[position] {
                position += 1
                let resolvedTag: YAML.Tag = tag == .nonSpecific ? .sequence : tag
                try define(
                    identifier,
                    node: .init(tag: resolvedTag, kind: .sequence(children))
                )
                return identifier
            }
            children.append(try composeNode())
        }
        throw .invalidEvent
    }

    private mutating func composeMapping(
        anchor: YAML.Serialization.Anchor?,
        tag: YAML.Tag
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        position += 1
        let identifier = try reserve(anchor: anchor)
        var entries: [YAML.Representation.Mapping.Entry] = []
        while position < events.count {
            if case .mappingEnd = events[position] {
                position += 1
                let resolvedTag: YAML.Tag = tag == .nonSpecific ? .mapping : tag
                try define(
                    identifier,
                    node: .init(tag: resolvedTag, kind: .mapping(entries))
                )
                return identifier
            }
            let key = try composeNode()
            let value = try composeNode()
            entries.append(.init(key: key, value: value))
        }
        throw .invalidEvent
    }

    private mutating func reserve(
        anchor: YAML.Serialization.Anchor?
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        guard UInt(count) < limits.nodes else { throw .nodeLimit }
        let identifier = builder.reserve()
        count += 1
        if let anchor { anchors[anchor] = identifier }
        return identifier
    }

    private mutating func define(
        _ identifier: YAML.Representation.Node.Identifier,
        node: YAML.Representation.Node
    ) throws(YAML.Compose.Error) {
        do throws(YAML.Representation.Graph.Error) {
            try builder.define(identifier, as: node)
        } catch let error {
            throw .graph(error)
        }
    }

    private func resolve(
        content: String,
        tag: YAML.Tag,
        style: YAML.Presentation.Style
    ) -> (tag: YAML.Tag, content: String) {
        guard tag == .nonSpecific else {
            let found = resolve(content)
            if found.tag == tag { return found }
            if tag == .floating, found.tag == .integer, let floating = Double(found.content) {
                return (tag, String(floating))
            }
            return (tag, content)
        }
        return style == .plain ? resolve(content) : (.string, content)
    }

    private func resolve(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch schema.identifier {
        case .failsafe:
            return (.string, content)

        case .json:
            return json(content)

        case .core:
            return core(content)
        }
    }

    private func json(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch content {
        case "null": return (.null, "null")

        case "true", "false": return (.boolean, content)

        default: break
        }
        var rest = ArraySlice(content.utf8)
        if rest.first == UInt8(ascii: "-") { rest = rest.dropFirst() }
        guard let first = rest.first, Self.isDigit(first) else { return (.string, content) }
        if first == UInt8(ascii: "0") {
            rest = rest.dropFirst()
        } else {
            _ = Self.digits(&rest)
        }
        if rest.isEmpty, let integer = Int(content) { return (.integer, String(integer)) }
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            _ = Self.digits(&rest)
        }
        guard Self.exponent(&rest), rest.isEmpty, let floating = Double(content) else {
            return (.string, content)
        }
        return (.floating, String(floating))
    }

    private func core(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch content {
        case "null", "Null", "NULL", "~", "": return (.null, "null")

        case "true", "True", "TRUE": return (.boolean, "true")

        case "false", "False", "FALSE": return (.boolean, "false")

        case ".inf", ".Inf", ".INF", "+.inf", "+.Inf", "+.INF":
            return (.floating, String(Double.infinity))

        case "-.inf", "-.Inf", "-.INF": return (.floating, String(-Double.infinity))

        case ".nan", ".NaN", ".NAN": return (.floating, String(Double.nan))

        default: break
        }
        if let integer = Int(content) { return (.integer, String(integer)) }
        if let integer = Self.radix(content, prefix: "0o", digits: "01234567", radix: 8) {
            return (.integer, String(integer))
        }
        if let integer = Self.radix(
            content,
            prefix: "0x",
            digits: "0123456789abcdefABCDEF",
            radix: 16
        ) {
            return (.integer, String(integer))
        }
        var rest = ArraySlice(content.utf8)
        if rest.first == UInt8(ascii: "-") || rest.first == UInt8(ascii: "+") {
            rest = rest.dropFirst()
        }
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            guard Self.digits(&rest) > 0 else { return (.string, content) }
        } else {
            guard Self.digits(&rest) > 0 else { return (.string, content) }
            if rest.first == UInt8(ascii: ".") {
                rest = rest.dropFirst()
                _ = Self.digits(&rest)
            }
        }
        guard Self.exponent(&rest), rest.isEmpty, let floating = Double(content) else {
            return (.string, content)
        }
        return (.floating, String(floating))
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }

    private static func digits(_ rest: inout ArraySlice<UInt8>) -> Int {
        let count = rest.prefix(while: isDigit).count
        rest = rest.dropFirst(count)
        return count
    }

    private static func exponent(_ rest: inout ArraySlice<UInt8>) -> Bool {
        guard rest.first == UInt8(ascii: "e") || rest.first == UInt8(ascii: "E") else {
            return true
        }
        rest = rest.dropFirst()
        if rest.first == UInt8(ascii: "-") || rest.first == UInt8(ascii: "+") {
            rest = rest.dropFirst()
        }
        return digits(&rest) > 0
    }

    private static func radix(
        _ content: String,
        prefix: String,
        digits: String,
        radix: Int
    ) -> Int? {
        guard content.hasPrefix(prefix) else { return nil }
        let body = content.dropFirst(prefix.count)
        guard !body.isEmpty, body.allSatisfy({ digits.contains($0) }) else { return nil }
        return Int(body, radix: radix)
    }

    private mutating func consumeStreamStart() -> Bool {
        guard position < events.count, case .streamStart = events[position] else { return false }
        position += 1
        return true
    }

    private mutating func consumeDocumentStart() -> Bool {
        guard position < events.count, case .documentStart = events[position] else { return false }
        position += 1
        return true
    }

    private mutating func consumeDocumentEnd() -> Bool {
        guard position < events.count, case .documentEnd = events[position] else { return false }
        position += 1
        return true
    }

    private mutating func consumeStreamEnd() -> Bool {
        guard position < events.count, case .streamEnd = events[position] else { return false }
        position += 1
        return true
    }
}
