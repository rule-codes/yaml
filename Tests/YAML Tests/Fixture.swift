import Lexer
import Text
import YAML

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

    static func text(_ source: String) -> String? {
        do throws(YAML.Parse.Error) {
            return try events(source).joined(separator: "\n")
        } catch {
            return nil
        }
    }

    static func contents(_ stream: YAML.Serialization.Stream) -> [String] {
        stream.events.compactMap { event in
            if case .scalar(let content, _, _, _, _) = event { content } else { nil }
        }
    }

    static func graphs(_ source: String) throws(Fixture.Error) -> [String] {
        let stream: YAML.Serialization.Stream
        do throws(YAML.Parse.Error) {
            stream = try YAML.Parse.events(source)
        } catch {
            throw .parse(error)
        }
        do throws(YAML.Compose.Error) {
            return try YAML.Compose.graphs(from: stream).map { describe($0.root, in: $0) }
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

        case .duplicateDirective(let position): "duplicateDirective " + describe(position)

        case .unsupportedVersion(let version, let position):
            "unsupportedVersion(\(version.major).\(version.minor)) " + describe(position)

        case .undefinedHandle(let handle, let position):
            "undefinedHandle(\(handle)) " + describe(position)

        case .invalidTag(let position): "invalidTag " + describe(position)

        case .keyLimit(let position): "keyLimit " + describe(position)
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

        case .sequenceStart(let anchor, let tag, let style, _):
            "+SEQ" + (style == .flow ? " []" : "") + describe(anchor) + describe(tag)

        case .sequenceEnd: "-SEQ"

        case .mappingStart(let anchor, let tag, let style, _):
            "+MAP" + (style == .flow ? " {}" : "") + describe(anchor) + describe(tag)

        case .mappingEnd: "-MAP"

        case .alias(let anchor, _): "=ALI *" + anchor.name

        case .scalar(let content, let anchor, let tag, let style, _):
            "=VAL" + describe(anchor) + (tag == .string && style != .plain ? "" : describe(tag))
                + " " + describe(style) + escape(content)
        }
    }

    private static func describe(_ tag: YAML.Tag) -> String {
        let core = "tag:yaml.org,2002:"
        return switch tag {
        case .nonSpecific: ""

        case .string: " <\(core)str>"

        case .sequence: " <\(core)seq>"

        case .mapping: " <\(core)map>"

        case .null: " <\(core)null>"

        case .boolean: " <\(core)bool>"

        case .integer: " <\(core)int>"

        case .floating: " <\(core)float>"

        case .local(let text), .global(let text): " <\(text)>"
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
        let escaped = content.utf8.flatMap { byte -> [UInt8] in
            switch byte {
            case UInt8(ascii: "\\"): Array(#"\\"#.utf8)

            case UInt8(ascii: "\n"): Array(#"\n"#.utf8)

            case UInt8(ascii: "\t"): Array(#"\t"#.utf8)

            case UInt8(ascii: "\r"): Array(#"\r"#.utf8)

            case 0x08: Array(#"\b"#.utf8)

            default: [byte]
            }
        }
        return String(decoding: escaped, as: UTF8.self)
    }
}
