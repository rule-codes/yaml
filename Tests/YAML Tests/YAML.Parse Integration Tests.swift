import Byte
import Testing
import YAML

extension `YAML.Parse Tests`.Test.Integration {
    @Test func `organization metadata file composes`() throws {
        let source = """
            # .github/metadata.yaml
            description: "Organization-level community-health defaults for swift-atoms."
            readme:
              family: G

            """
        #expect(
            try Fixture.graph(source)
                == #"{"description": "Organization-level community-health defaults for swift-atoms.", "readme": {"family": "G"}}"#
        )
    }

    @Test func `package metadata file composes`() throws {
        let source = """
            description: "Dispatch-free capability protocol and shared namespace for Swift."
            topics:
              - primitives
              - buffer
            homepage: "https://swift-institute.org"
            platforms: apple,linux
            readme:
              family: E
            class: pre-institute
            destination: swift-compositions
            layer: atoms

            """
        let expected =
            #"{"description": "Dispatch-free capability protocol and shared namespace for Swift.", "#
            + #""topics": ["primitives", "buffer"], "homepage": "https://swift-institute.org", "#
            + #""platforms": "apple,linux", "readme": {"family": "E"}, "class": "pre-institute", "#
            + #""destination": "swift-compositions", "layer": "atoms"}"#
        #expect(try Fixture.graph(source) == expected)
    }

    @Test func `parsing assigns no types to block content`() throws {
        let events = try Fixture.events("a: true\nb: \"true\"\nc:\n")
        #expect(
            events == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL :true", "=VAL :b", "=VAL \"true", "=VAL :c",
                "=VAL :", "-MAP", "-DOC", "-STR",
            ]
        )
        #expect(try Fixture.graph("a: true\nb: \"true\"\nc:\n") == #"{"a": true, "b": "true", "c": null}"#)
    }

    @Test func `empty value is null under core and an empty string under json and failsafe`() throws {
        #expect(try Fixture.graph("a:\nb: ~\n", schema: .core) == #"{"a": null, "b": null}"#)
        #expect(try Fixture.graph("a:\nb: ~\n", schema: .json) == #"{"a": "", "b": "~"}"#)
        #expect(try Fixture.graph("a:\nb: ~\n", schema: .failsafe) == #"{"a": "", "b": "~"}"#)
    }

    @Test func `depth limit bounds block nesting`() throws {
        let mappings = "a:\n  b:\n    c: d\n"
        #expect(Fixture.failure(mappings, limits: YAML.Limits(depth: 2)) == .depthLimit)
        #expect(Fixture.failure(mappings, limits: YAML.Limits(depth: 3)) == nil)
        let sequences = "- - - a\n"
        #expect(Fixture.failure(sequences, limits: YAML.Limits(depth: 2)) == .depthLimit)
        #expect(Fixture.failure(sequences, limits: YAML.Limits(depth: 3)) == nil)
        let compact = "a:\n- b:\n  - c\n"
        #expect(Fixture.failure(compact, limits: YAML.Limits(depth: 3)) == .depthLimit)
        #expect(Fixture.failure(compact, limits: YAML.Limits(depth: 4)) == nil)
    }

    @Test func `depth limit bounds input that only opens nodes`() {
        #expect(Fixture.failure(String(repeating: "- ", count: 100_000)) == .depthLimit)
        #expect(Fixture.failure(String(repeating: "? ", count: 100_000)) == .depthLimit)
        let nested = (0..<200).map { String(repeating: " ", count: $0) + "a:\n" }.joined()
        #expect(Fixture.failure(nested) == .depthLimit)
        #expect(Fixture.failure(String(repeating: "[", count: 100_000)) == .depthLimit)
    }

    @Test func `scalar limit bounds plain and quoted scalars over their folded lines`() throws {
        #expect(Fixture.failure("a: 0123456789\n", limits: YAML.Limits(scalarLength: 9)) == .scalarLimit)
        #expect(Fixture.failure("a: 0123456789\n", limits: YAML.Limits(scalarLength: 10)) == nil)
        #expect(Fixture.failure("a: 01234\n  56789\n", limits: YAML.Limits(scalarLength: 10)) == .scalarLimit)
        #expect(Fixture.failure("a: 01234\n  56789\n", limits: YAML.Limits(scalarLength: 11)) == nil)
        #expect(Fixture.failure("a: \"01234\n  56789\"\n", limits: YAML.Limits(scalarLength: 10)) == .scalarLimit)
        #expect(Fixture.failure("a: \"01234\n  56789\"\n", limits: YAML.Limits(scalarLength: 11)) == nil)
    }

    @Test func `input limit bounds the octets of text and of bytes`() throws {
        #expect(Fixture.failure("é", limits: YAML.Limits(inputBytes: 1)) == .inputLimit)
        #expect(Fixture.failure("é", limits: YAML.Limits(inputBytes: 2)) == nil)
        let bytes = "é".utf8.map { Byte(bitPattern: $0) }
        #expect(try Fixture.contents(YAML.Parse.events(bytes, limits: YAML.Limits(inputBytes: 2))) == ["é"])
        #expect(throws: YAML.Parse.Error.inputLimit) {
            try YAML.Parse.events(bytes, limits: YAML.Limits(inputBytes: 1))
        }
    }

    @Test func `limits take the largest number`() throws {
        let limits = YAML.Limits(
            inputBytes: .max,
            events: .max,
            depth: .max,
            scalarLength: .max,
            nodes: .max,
            aliases: .max
        )
        #expect(try Fixture.graph("a: [&b 'c', *b]\n", limits: limits) == #"{"a": ["c", "c"]}"#)
    }

    @Test func `event limit counts the events of block collections`() throws {
        #expect(Fixture.failure("a: b\n", limits: YAML.Limits(events: 7)) == .eventLimit)
        #expect(try Fixture.events("a: b\n", limits: YAML.Limits(events: 8)).count == 8)
    }

    @Test func `node limit counts block nodes and empty values`() throws {
        #expect(throws: Fixture.Error.compose(.nodeLimit)) {
            _ = try Fixture.graph("a:\nb:\n", limits: YAML.Limits(nodes: 4))
        }
        #expect(try Fixture.graph("a:\nb:\n", limits: YAML.Limits(nodes: 5)) == #"{"a": null, "b": null}"#)
    }
}
