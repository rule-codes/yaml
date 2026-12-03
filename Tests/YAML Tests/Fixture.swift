import Lexer
import Text
import YAML
import YAML_Org_YAML

enum Fixture {}

extension Fixture {
    static func events(
        _ source: String,
        limits: YAML.Limits = .default
    ) throws(YAML.Parse.Error) -> [String] {
        try YAML.Parse.events(source, limits: limits).events.map(describe)
    }

    static func graph(
        _ source: String,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default
    ) throws(Fixture.Error) -> String {
        let stream: YAML.Serialization.Stream
        do throws(YAML.Parse.Error) {
            stream = try YAML.Parse.events(source, limits: limits)
        } catch {
            throw .parse(error)
        }
        do throws(YAML.Compose.Error) {
            let graph = try YAML.Compose.graph(from: stream, schema: schema, limits: limits)
            return describe(graph.root, in: graph)
        } catch {
            throw .compose(error)
        }
    }

    static func failure(_ source: String, limits: YAML.Limits = .default) -> YAML.Parse.Error? {
        do throws(YAML.Parse.Error) {
            _ = try YAML.Parse.events(source, limits: limits)
            return nil
        } catch {
            return error
        }
    }

    static func refusal(_ source: String, limits: YAML.Limits = .default) -> String? {
        switch failure(source, limits: limits) {
        case nil: nil

        case .inputLimit: "inputLimit"

        case .eventLimit: "eventLimit"

        case .depthLimit: "depthLimit"

        case .scalarLimit: "scalarLimit"

        case .invalidEncoding(let position): "invalidEncoding " + describe(position)

        case .unexpectedCharacter(let character, let position):
            "unexpectedCharacter(\(character)) " + describe(position)

        case .unexpectedEnd(let position): "unexpectedEnd " + describe(position)

        case .trailingContent(let position): "trailingContent " + describe(position)

        case .invalidIndentation(let position): "invalidIndentation " + describe(position)

        case .tabIndentation(let position): "tabIndentation " + describe(position)

        case .unsupported(let construct, let position):
            "unsupported(\(construct)) " + describe(position)
        }
    }

    private static func describe(_ position: Lexer.Position) -> String {
        String(describing: position.location)
    }

    private static func describe(_ event: YAML.Serialization.Event) -> String {
        switch event {
        case .streamStart: "+STR"

        case .streamEnd: "-STR"

        case .documentStart(let explicit, _, _): explicit ? "+DOC ---" : "+DOC"

        case .documentEnd(let explicit, _): explicit ? "-DOC ..." : "-DOC"

        case .sequenceStart(let anchor, _, let style, _):
            "+SEQ" + (style == .flow ? " []" : "") + describe(anchor)

        case .sequenceEnd: "-SEQ"

        case .mappingStart(let anchor, _, let style, _):
            "+MAP" + (style == .flow ? " {}" : "") + describe(anchor)

        case .mappingEnd: "-MAP"

        case .alias(let anchor, _): "=ALI *" + anchor.name

        case .scalar(let content, let anchor, _, let style, _):
            "=VAL" + describe(anchor) + " " + describe(style) + escape(content)
        }
    }

    private static func describe(_ anchor: YAML.Serialization.Anchor?) -> String {
        anchor.map { " &" + $0.name } ?? ""
    }

    private static func describe(_ style: YAML.Presentation.Style) -> String {
        switch style {
        case .plain: ":"

        case .singleQuoted: "'"

        case .doubleQuoted: "\""

        case .literal: "|"

        case .folded: ">"

        case .block, .flow: "?"
        }
    }

    private static func describe(
        _ identifier: YAML.Representation.Node.Identifier,
        in graph: YAML.Representation.Graph
    ) -> String {
        guard let node = graph[identifier] else { return "?" }
        switch node.kind {
        case .scalar(let content):
            return node.tag == .string ? "\"" + escape(content) + "\"" : content

        case .sequence(let children):
            return "[" + children.map { describe($0, in: graph) }.joined(separator: ", ") + "]"

        case .mapping(let entries):
            let pairs = entries.map {
                describe($0.key, in: graph) + ": " + describe($0.value, in: graph)
            }
            return "{" + pairs.joined(separator: ", ") + "}"
        }
    }

    private static func escape(_ content: String) -> String {
        var escaped = ""
        for character in content {
            switch character {
            case "\\": escaped += "\\\\"

            case "\n": escaped += "\\n"

            case "\t": escaped += "\\t"

            case "\r": escaped += "\\r"

            default: escaped.append(character)
            }
        }
        return escaped
    }
}
