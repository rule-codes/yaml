import Lexer
import Text
import YAML

extension Fixture {
    static let mark = Lexer.Position(offset: .init(0), location: .init(line: 1, column: 1))

    static func unmarked(_ stream: YAML.Serialization.Stream) -> [YAML.Serialization.Event] {
        stream.events.map { event in
            switch event {
            case .streamStart: .streamStart(mark)

            case .streamEnd: .streamEnd(mark)

            case .documentStart(let explicit, let directives, _):
                .documentStart(explicit: explicit, directives: directives, mark: mark)

            case .documentEnd(let explicit, _): .documentEnd(explicit: explicit, mark: mark)

            case .scalar(let content, let anchor, let tag, let style, _):
                .scalar(content: content, anchor: anchor, tag: tag, style: style, mark: mark)

            case .sequenceStart(let anchor, let tag, let style, _):
                .sequenceStart(anchor: anchor, tag: tag, style: style, mark: mark)

            case .sequenceEnd: .sequenceEnd(mark)

            case .mappingStart(let anchor, let tag, let style, _):
                .mappingStart(anchor: anchor, tag: tag, style: style, mark: mark)

            case .mappingEnd: .mappingEnd(mark)

            case .alias(let anchor, _): .alias(anchor, mark)
            }
        }
    }

    static func document(
        _ events: [YAML.Serialization.Event],
        directives: [YAML.Presentation.Directive] = []
    ) -> YAML.Serialization.Stream {
        .init(
            events: [
                .streamStart(mark), .documentStart(explicit: false, directives: directives, mark: mark),
            ] + events + [.documentEnd(explicit: false, mark: mark), .streamEnd(mark)]
        )
    }

    static func scalar(
        _ content: String,
        _ style: YAML.Presentation.Style = .plain,
        tag: YAML.Tag = .nonSpecific,
        anchor: String? = nil
    ) -> YAML.Serialization.Event {
        .scalar(content: content, anchor: anchor.map { .init($0) }, tag: tag, style: style, mark: mark)
    }

    static func sequence(
        _ children: [YAML.Serialization.Event],
        _ style: YAML.Presentation.Style = .block,
        tag: YAML.Tag = .nonSpecific,
        anchor: String? = nil
    ) -> [YAML.Serialization.Event] {
        [.sequenceStart(anchor: anchor.map { .init($0) }, tag: tag, style: style, mark: mark)] + children
            + [.sequenceEnd(mark)]
    }

    static func mapping(
        _ children: [YAML.Serialization.Event],
        _ style: YAML.Presentation.Style = .block,
        tag: YAML.Tag = .nonSpecific,
        anchor: String? = nil
    ) -> [YAML.Serialization.Event] {
        [.mappingStart(anchor: anchor.map { .init($0) }, tag: tag, style: style, mark: mark)] + children
            + [.mappingEnd(mark)]
    }

    static func rewritten(
        _ source: String,
        _ options: YAML.Present.Options = .default
    ) throws -> String {
        try YAML.Present.text(from: YAML.Parse.events(source), options: options)
    }

    static func refusal(
        _ stream: YAML.Serialization.Stream,
        limits: YAML.Limits = .default,
        options: YAML.Present.Options = .default
    ) -> YAML.Present.Error? {
        do throws(YAML.Present.Error) {
            _ = try YAML.Present.text(from: stream, limits: limits, options: options)
            return nil
        } catch {
            return error
        }
    }

    static func composed(
        _ source: String,
        schema: YAML.Compose.Schema = .core
    ) throws -> YAML.Representation.Graph {
        try YAML.Compose.graph(from: YAML.Parse.events(source), schema: schema)
    }

    static func written(
        _ graph: YAML.Representation.Graph,
        _ options: YAML.Serialize.Options = .default
    ) throws -> String {
        try YAML.Present.text(from: YAML.Serialize.stream(from: graph, options: options))
    }
}
