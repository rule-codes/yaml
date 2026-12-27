import Testing
import YAML

@Suite
struct `YAML.Compose Tests` {
    @Test func `each document of a stream is composed on its own`() throws {
        #expect(try Fixture.graphs("&a 1\n--- [&a 2, *a]\n") == ["1", "[2, 2]"])
        #expect(throws: Fixture.Error.compose(.undefinedAnchor(.init("a")))) {
            _ = try Fixture.graphs("&a 1\n--- *a\n")
        }
    }

    @Test func `one graph asks for exactly one document`() throws {
        #expect(throws: Fixture.Error.compose(.severalDocuments)) { _ = try Fixture.graph("a\n--- b\n") }
        #expect(throws: Fixture.Error.compose(.empty)) { _ = try Fixture.graph("") }
    }

    @Test func `alias means the latest node before it that has the anchor`() throws {
        #expect(try Fixture.graph("[&a 1, *a, &a 2, *a, *a]") == "[1, 1, 2, 2, 2]")
        #expect(try Fixture.graph("[&a 1, {k: *a, &a l: *a}]") == #"[1, {"k": 1, "l": "l"}]"#)
    }

    @Test func `limits hold for all documents of a stream together`() throws {
        let stream = try YAML.Parse.events("[a]\n--- [b]\n")
        #expect(try YAML.Compose.graphs(from: stream, limits: .init(nodes: 4)).count == 2)
        #expect(throws: YAML.Compose.Error.nodeLimit) {
            _ = try YAML.Compose.graphs(from: stream, limits: .init(nodes: 3))
        }
    }

    private func refusal(
        _ events: [YAML.Serialization.Event],
        limits: YAML.Limits = .default
    ) -> YAML.Compose.Error? {
        do throws(YAML.Compose.Error) {
            _ = try YAML.Compose.graphs(from: .init(events: events), limits: limits)
            return nil
        } catch {
            return error
        }
    }

    @Test func `stream that is not well formed is refused`() {
        let mark = Fixture.mark
        let document = Fixture.document([Fixture.scalar("a")]).events
        #expect(refusal(document) == nil)
        #expect(refusal([]) == .invalidEvent)
        #expect(refusal(Array(document.dropFirst())) == .invalidEvent)
        for count in 1..<document.count { #expect(refusal(Array(document.prefix(count))) == .invalidEvent) }
        #expect(refusal(document + [.streamEnd(mark)]) == .invalidEvent)
        #expect(refusal(Fixture.document([]).events) == .invalidEvent)
        #expect(refusal(Fixture.document([Fixture.scalar("a"), Fixture.scalar("b")]).events) == .invalidEvent)
        for collection in [Fixture.sequence([Fixture.scalar("a")]), Fixture.mapping([Fixture.scalar("a"), Fixture.scalar("b")])] {
            let events = Fixture.document(collection).events
            for count in 1..<events.count { #expect(refusal(Array(events.prefix(count))) == .invalidEvent) }
        }
    }

    @Test func `quoted scalar without a tag is text`() throws {
        let graph = try YAML.Compose.graph(from: Fixture.document([Fixture.scalar("1", .singleQuoted)]))
        #expect(graph[graph.root] == .init(tag: .string, kind: .scalar("1")))
    }

    @Test func `aliases have a bound`() throws {
        let stream = try YAML.Parse.events("[&a 1, *a, *a]")
        #expect(try YAML.Compose.graphs(from: stream, limits: .init(aliases: 2)).count == 1)
        #expect(refusal(stream.events, limits: .init(aliases: 1)) == .aliasLimit)
    }

    @Test func `key twice in a mapping is refused`() throws {
        let events = try YAML.Parse.events("a: 1\na: 2\n").events
        guard case .graph(.duplicateKey) = refusal(events) else {
            Issue.record("Expected a duplicate key")
            return
        }
    }

    @Test(
        arguments: [
            (.core, "0x", .string, "0x"), (.core, "0xG", .string, "0xG"), (.core, "0o8", .string, "0o8"),
            (.core, "0o17", .integer, "15"), (.core, "0xFf", .integer, "255"),
            (.core, "0x1FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF", .integer, "0x1FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF"),
            (.core, "-012", .integer, "-12"), (.core, "+0", .integer, "0"), (.core, "9", .integer, "9"),
            (.core, "/", .string, "/"), (.core, ":", .string, ":"), (.core, "-", .string, "-"), (.core, "+", .string, "+"),
            (.core, ".", .string, "."), (.core, ".5", .floating, "0.5"), (.core, "-.5", .floating, "-0.5"),
            (.core, "1.", .floating, "1.0"), (.core, "+1.5e+3", .floating, "1500.0"), (.core, "1E-1", .floating, "0.1"),
            (.core, "1e", .string, "1e"), (.core, "1e+", .string, "1e+"), (.core, "1.5x", .string, "1.5x"),
            (.core, "1e3x", .string, "1e3x"), (.core, "TRUE", .boolean, "true"), (.core, "False", .boolean, "false"),
            (.core, "NULL", .null, "null"), (.core, "+.INF", .floating, "inf"), (.core, "-.Inf", .floating, "-inf"),
            (.core, ".NAN", .floating, "nan"),
            (.json, "null", .null, "null"), (.json, "true", .boolean, "true"), (.json, "false", .boolean, "false"),
            (.json, "0", .integer, "0"), (.json, "-0", .integer, "0"), (.json, "-12", .integer, "-12"),
            (.json, "+1", .string, "+1"), (.json, "01", .string, "01"), (.json, "-", .string, "-"),
            (.json, "0.5", .floating, "0.5"), (.json, "-1.5e3", .floating, "-1500.0"), (.json, "1e2", .floating, "100.0"),
            (.json, "1.", .floating, "1.0"), (.json, ".5", .string, ".5"), (.json, "1e", .string, "1e"),
            (.json, "1x", .string, "1x"), (.json, "1.5x", .string, "1.5x"),
            (.failsafe, "1", .string, "1"), (.failsafe, "null", .string, "null"),
        ] as [(YAML.Compose.Schema, String, YAML.Tag, String)]
    )
    func `schema gives a plain scalar its tag and its canonical content`(
        _ schema: YAML.Compose.Schema,
        _ content: String,
        _ tag: YAML.Tag,
        _ canonical: String
    ) throws {
        let graph = try YAML.Compose.graph(from: Fixture.document([Fixture.scalar(content)]), schema: schema)
        #expect(graph[graph.root] == .init(tag: tag, kind: .scalar(canonical)))
    }
}
