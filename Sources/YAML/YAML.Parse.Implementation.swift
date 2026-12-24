internal import Lexer

extension YAML.Parse {
    struct Implementation {
        let scalars: [Unicode.Scalar]
        let encoding: Encoding
        let limits: YAML.Limits
        let options: YAML.Parse.Options
        var cursor = Cursor()
        var flow = 0
        var floor = -1
        var isDelimited = false
        var isOpen = true
        var released = 0
        var handles: [String: String] = [:]
        var output: [YAML.Serialization.Event] = []

        init(
            scalars: [Unicode.Scalar],
            encoding: Encoding,
            limits: YAML.Limits,
            options: YAML.Parse.Options
        ) {
            self.scalars = scalars
            self.encoding = encoding
            self.limits = limits
            self.options = options
        }
    }
}

extension YAML.Parse.Implementation {
    mutating func append(_ event: YAML.Serialization.Event) throws(YAML.Parse.Error) {
        try insert(event, at: output.count)
    }

    mutating func insert(
        _ event: YAML.Serialization.Event,
        at index: Int
    ) throws(YAML.Parse.Error) {
        guard UInt(released + output.count) < limits.events else { throw .eventLimit }
        output.insert(event, at: index)
    }

    mutating func scalar(
        _ content: String,
        _ properties: Properties,
        style: YAML.Presentation.Style,
        mark: Lexer.Position
    ) throws(YAML.Parse.Error) {
        try append(Self.scalar(content, properties, style: style, mark: mark))
        isDelimited = style != .plain
    }

    mutating func apply(
        _ properties: Properties,
        to candidate: Candidate
    ) throws(YAML.Parse.Error) {
        guard !properties.isEmpty else { return }
        guard let joined = properties.joined(candidate.properties) else {
            throw unexpected(at: candidate.start)
        }
        switch output[candidate.index] {
        case .scalar(let content, _, _, let style, let mark):
            output[candidate.index] = Self.scalar(content, joined, style: style, mark: mark)

        case .sequenceStart(_, _, let style, let mark):
            output[candidate.index] = Self.sequence(joined, style: style, mark: mark)

        case .mappingStart(_, _, let style, let mark):
            output[candidate.index] = Self.mapping(joined, style: style, mark: mark)

        default:
            throw unexpected(at: candidate.start)
        }
    }

    private static func scalar(
        _ content: String,
        _ properties: Properties,
        style: YAML.Presentation.Style,
        mark: Lexer.Position
    ) -> YAML.Serialization.Event {
        .scalar(
            content: content,
            anchor: properties.anchor,
            tag: properties.tag(kind: .string, implicit: style == .plain ? .nonSpecific : .string),
            style: style,
            mark: mark
        )
    }

    static func sequence(
        _ properties: Properties,
        style: YAML.Presentation.Style,
        mark: Lexer.Position
    ) -> YAML.Serialization.Event {
        .sequenceStart(
            anchor: properties.anchor,
            tag: properties.tag(kind: .sequence),
            style: style,
            mark: mark
        )
    }

    static func mapping(
        _ properties: Properties,
        style: YAML.Presentation.Style,
        mark: Lexer.Position
    ) -> YAML.Serialization.Event {
        .mappingStart(
            anchor: properties.anchor,
            tag: properties.tag(kind: .mapping),
            style: style,
            mark: mark
        )
    }
}
