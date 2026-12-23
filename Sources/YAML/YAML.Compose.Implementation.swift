import Lexer
extension YAML.Compose {
    struct Implementation {
        private let events: [YAML.Serialization.Event]
        private let schema: Schema
        private let limits: YAML.Limits
        private var position = 0
        private var aliases = 0
        private var anchors: [YAML.Serialization.Anchor: YAML.Representation.Node.Identifier] = [:]
        private var builder = YAML.Representation.Graph.Builder()
        private var total = 0
        private var origins: [YAML.Compose.Origin] = []
        private(set) var failure: Lexer.Position?

        init(events: [YAML.Serialization.Event], schema: Schema, limits: YAML.Limits) {
            self.events = events
            self.schema = schema
            self.limits = limits
        }
    }
}

extension YAML.Compose.Implementation {
    mutating func compose() throws(YAML.Compose.Error) -> [YAML.Compose.Document] {
        guard consumeStreamStart() else { throw .invalidEvent }
        var documents: [YAML.Compose.Document] = []
        while consumeDocumentStart() {
            anchors.removeAll()
            builder = YAML.Representation.Graph.Builder()
            origins.removeAll(keepingCapacity: true)
            let root = try composeNode()
            guard consumeDocumentEnd() else { throw .invalidEvent }
            do throws(YAML.Representation.Graph.Error) {
                documents.append(.init(graph: try builder.finalize(root: root), origins: origins))
            } catch let error {
                if case .duplicateKey(let key) = error { failure = key.value(in: origins)?.mark }
                throw .graph(error)
            }
        }
        guard consumeStreamEnd(), position == events.count else { throw .invalidEvent }
        return documents
    }

    private mutating func composeNode() throws(YAML.Compose.Error)
        -> YAML.Representation.Node.Identifier
    {
        guard position < events.count else { throw .invalidEvent }
        switch events[position] {
        case .scalar(let content, let anchor, let tag, let style, let mark):
            position += 1
            let isImplicit = tag == .nonSpecific && style == .plain
            let origin = YAML.Compose.Origin(mark: mark, text: content, isImplicit: isImplicit)
            let identifier = try reserve(anchor: anchor, origin: origin)
            let resolved = resolve(content: content, tag: tag, style: style)
            try define(identifier, node: .init(tag: resolved.tag, kind: .scalar(resolved.content)))
            return identifier

        case .alias(let anchor, let mark):
            position += 1
            aliases += 1
            failure = mark
            guard UInt(aliases) <= limits.aliases else { throw .aliasLimit }
            guard let identifier = anchors[anchor] else { throw .undefinedAnchor(anchor) }
            failure = nil
            return identifier

        case .sequenceStart(let anchor, let tag, _, let mark):
            return try composeSequence(anchor: anchor, tag: tag, mark: mark)

        case .mappingStart(let anchor, let tag, _, let mark):
            return try composeMapping(anchor: anchor, tag: tag, mark: mark)

        default:
            throw .invalidEvent
        }
    }

    private mutating func composeSequence(
        anchor: YAML.Serialization.Anchor?,
        tag: YAML.Tag,
        mark: Lexer.Position
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        position += 1
        let origin = YAML.Compose.Origin(mark: mark, text: "", isImplicit: false)
        let identifier = try reserve(anchor: anchor, origin: origin)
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
        tag: YAML.Tag,
        mark: Lexer.Position
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        position += 1
        let origin = YAML.Compose.Origin(mark: mark, text: "", isImplicit: false)
        let identifier = try reserve(anchor: anchor, origin: origin)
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
        anchor: YAML.Serialization.Anchor?,
        origin: YAML.Compose.Origin
    ) throws(YAML.Compose.Error) -> YAML.Representation.Node.Identifier {
        guard UInt(total) < limits.nodes else {
            failure = origin.mark
            throw .nodeLimit
        }
        total += 1
        let identifier = builder.reserve()
        origins.append(origin)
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
            let found = schema.resolve(content)
            if found.tag == tag { return found }
            if tag == .floating, found.tag == .integer, let floating = Double(found.content) {
                return (tag, String(floating))
            }
            return (tag, content)
        }
        return style == .plain ? schema.resolve(content) : (.string, content)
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
