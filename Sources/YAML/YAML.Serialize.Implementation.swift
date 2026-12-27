import Graph
internal import Lexer
internal import Ordinal
import Tagged

extension YAML.Serialize {
    struct Implementation {
        private let graph: YAML.Representation.Graph
        private let limits: YAML.Limits
        private let options: Options
        private var shared: Set<Identifier> = []
        private var anchors: [Identifier: YAML.Serialization.Anchor] = [:]
        private var output: [YAML.Serialization.Event]

        init(
            graph: YAML.Representation.Graph,
            output: [YAML.Serialization.Event],
            limits: YAML.Limits,
            options: Options
        ) {
            self.graph = graph
            self.limits = limits
            self.options = options
            self.output = output
        }
    }
}

extension YAML.Serialize.Implementation {
    private typealias Identifier = YAML.Representation.Node.Identifier

    static let mark = YAML.Parse.Implementation.Cursor(.utf8).mark

    consuming func serialize() throws(YAML.Serialize.Error) -> [YAML.Serialization.Event] {
        findShared()
        try serialize(graph.root, depth: 0, isKey: false)
        return output
    }

    private mutating func findShared() {
        if case .scalar = graph.node(at: graph.root).kind { return }
        var visited: Set<Identifier> = []
        var pending = [graph.root]
        while let identifier = pending.popLast() {
            guard visited.insert(identifier).inserted else {
                shared.insert(identifier)
                continue
            }
            switch graph.node(at: identifier).kind {
            case .scalar: break

            case .sequence(let children): pending.append(contentsOf: children)

            case .mapping(let entries):
                for entry in entries {
                    pending.append(entry.key)
                    pending.append(entry.value)
                }
            }
        }
    }

    private mutating func serialize(
        _ identifier: Identifier,
        depth: UInt,
        isKey: Bool
    ) throws(YAML.Serialize.Error) {
        if let anchor = anchors[identifier] {
            output.append(.alias(anchor, Self.mark))
            return
        }
        var anchor: YAML.Serialization.Anchor?
        if shared.contains(identifier) {
            anchor = .init("a\(anchors.count + 1)")
            anchors[identifier] = anchor
        }
        let node = graph.node(at: identifier)
        let style: YAML.Presentation.Style = options.collections == .flow ? .flow : .block
        switch node.kind {
        case .scalar(let content):
            output.append(scalar(content, tag: node.tag, anchor: anchor, isKey: isKey))

        case .sequence(let children):
            let tag: YAML.Tag = node.tag == .sequence ? .nonSpecific : node.tag
            output.append(.sequenceStart(anchor: anchor, tag: tag, style: style, mark: Self.mark))
            for child in children { try serialize(child, depth: deeper(depth), isKey: false) }
            output.append(.sequenceEnd(Self.mark))

        case .mapping(let entries):
            let tag: YAML.Tag = node.tag == .mapping ? .nonSpecific : node.tag
            output.append(.mappingStart(anchor: anchor, tag: tag, style: style, mark: Self.mark))
            for entry in options.order == .sorted ? sorted(entries) : entries {
                try serialize(entry.key, depth: deeper(depth), isKey: true)
                try serialize(entry.value, depth: deeper(depth), isKey: false)
            }
            output.append(.mappingEnd(Self.mark))
        }
    }

    private func deeper(_ depth: UInt) throws(YAML.Serialize.Error) -> UInt {
        guard let below = limits.depth(below: depth) else { throw .depthLimit }
        return below
    }

    private func sorted(
        _ entries: [YAML.Representation.Mapping.Entry]
    ) -> [YAML.Representation.Mapping.Entry] {
        entries.sorted { left, right in
            switch (graph.node(at: left.key).kind, graph.node(at: right.key).kind) {
            case (.scalar(let first), .scalar(let second)): first < second

            case (.scalar, _): true

            default: false
            }
        }
    }

    private func scalar(
        _ content: String,
        tag: YAML.Tag,
        anchor: YAML.Serialization.Anchor?,
        isKey: Bool
    ) -> YAML.Serialization.Event {
        var content = content
        var written = tag
        var style = YAML.Presentation.Style.plain
        if tag == .string {
            if content.utf8.contains(UInt8(ascii: "\n")) {
                style = isKey ? .doubleQuoted : .literal
            } else if content.isEmpty || options.schema.resolve(content).tag != .string {
                style = .singleQuoted
            } else {
                written = .nonSpecific
            }
        } else {
            let spelling = Self.spelling(content, tag: tag)
            if options.schema.resolve(spelling).tag == tag {
                content = spelling
                written = .nonSpecific
            }
        }
        return .scalar(content: content, anchor: anchor, tag: written, style: style, mark: Self.mark)
    }

    private static func spelling(_ content: String, tag: YAML.Tag) -> String {
        switch (tag, content) {
        case (.null, ""): "null"

        case (.floating, "inf"): ".inf"

        case (.floating, "-inf"): "-.inf"

        case (.floating, "nan"): ".nan"

        default: content
        }
    }
}
