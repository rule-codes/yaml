import Testing
import YAML

@Suite
struct `YAML.Serialize Tests` {
    @Test func `node used twice gets an anchor and aliases`() throws {
        let graph = try Fixture.composed("[&x {a: 1}, *x, b, &y c, *y]")
        let text = try Fixture.written(graph)
        #expect(text == "- &a1\n  a: 1\n- *a1\n- b\n- &a2 c\n- *a2\n")
        #expect(try Fixture.composed(text) == graph)
    }

    @Test func `node used twice below a key or a value of a mapping gets an anchor`() throws {
        #expect(try Fixture.written(Fixture.composed("? [&x a, *x]\n: b\n")) == "? - &a1 a\n  - *a1\n: b\n")
        #expect(try Fixture.written(Fixture.composed("b: [&x a, *x]\n")) == "b:\n  - &a1 a\n  - *a1\n")
    }

    @Test func `null without text is written as null`() throws {
        var builder = YAML.Representation.Graph.Builder()
        let root = builder.reserve()
        try builder.define(root, as: .init(tag: .null, kind: .scalar("")))
        #expect(try Fixture.written(builder.finalize(root: root), .init(schema: .json)) == "null\n")
    }

    @Test func `cycle is closed by an alias`() throws {
        let graph = try Fixture.composed("&x\na: [*x]\n? *x\n: b\n")
        let text = try Fixture.written(graph)
        #expect(text == "&a1\na:\n  - *a1\n*a1 : b\n")
        #expect(try Fixture.composed(text).root == Fixture.composed(text).root)
        #expect(try Fixture.written(Fixture.composed(text)) == text)
    }

    @Test(
        arguments: [
            (.core, "yes", "yes\n"),
            (.core, "012", "'012'\n"),
            (.core, "null", "'null'\n"),
            (.core, "~", "'~'\n"),
            (.core, "1e3", "'1e3'\n"),
            (.core, "0x1F", "'0x1F'\n"),
            (.core, "", "''\n"),
            (.json, "~", "~\n"),
            (.json, "012", "012\n"),
            (.json, "true", "'true'\n"),
            (.failsafe, "null", "null\n"),
            (.core, "a\nb\n", "|\n  a\n  b\n"),
        ] as [(YAML.Compose.Schema, String, String)]
    )
    func `string that would read back as another type is quoted`(
        _ schema: YAML.Compose.Schema,
        _ content: String,
        _ expected: String
    ) throws {
        var builder = YAML.Representation.Graph.Builder()
        let root = builder.reserve()
        try builder.define(root, as: .init(tag: .string, kind: .scalar(content)))
        let graph = try builder.finalize(root: root)
        let text = try Fixture.written(graph, .init(schema: schema))
        #expect(text == expected)
        #expect(try Fixture.composed(text, schema: schema) == graph)
    }

    @Test func `value is tagged only where its text does not give its type`() throws {
        let source = "[1, 1.5, .inf, -.inf, .nan, true, null, !!float 2, !x a, !!set {}, !!int a]"
        let graph = try Fixture.composed(source)
        let text = try Fixture.written(graph, .init(collections: .flow))
        #expect(
            text == "[1, 1.5, .inf, -.inf, .nan, true, null, 2.0, !x a, !!set {}, !!int a]\n"
        )
        #expect(try Fixture.composed(text) == graph)
        #expect(
            try Fixture.written(graph, .init(schema: .failsafe, collections: .flow)).hasPrefix("[!!int 1,")
        )
    }

    @Test func `keys keep the order of the graph or are sorted`() throws {
        let graph = try Fixture.composed("{b: 1, [c]: 2, a: {d: 3, c: 4}}")
        #expect(try Fixture.written(graph) == "b: 1\n? - c\n: 2\na:\n  d: 3\n  c: 4\n")
        #expect(
            try Fixture.written(graph, .init(order: .sorted)) == "a:\n  c: 4\n  d: 3\nb: 1\n? - c\n: 2\n"
        )
    }

    @Test func `several graphs are several documents`() throws {
        let graphs = try YAML.Compose.graphs(from: YAML.Parse.events("&a [x, *a]\n--- b\n---\n"))
        let text = try YAML.Present.text(from: YAML.Serialize.stream(from: graphs))
        #expect(text == "&a1\n- x\n- *a1\n--- b\n--- null\n")
        #expect(try YAML.Present.text(from: YAML.Serialize.stream(from: [])).isEmpty)
    }

    @Test func `tag that only a handle can write gets one`() throws {
        let source = "%TAG !e! ta\n%TAG !f! x:b/\n--- [!e!a b, !f!%C3%A9 c, !f!%20 d, !<x:b/e> f]\n"
        let graph = try Fixture.composed(source)
        let text = try Fixture.written(graph)
        #expect(
            text == "%TAG !1! t\n%TAG !2! x:b/\n---\n- !1!aa b\n- !2!%C3%A9 c\n- !2!%20 d\n- !2!e f\n"
        )
        #expect(try Fixture.composed(text) == graph)
        #expect(try Fixture.composed(Fixture.written(graph, .init(collections: .flow))) == graph)
    }

    @Test func `prefixes that differ only in composition get a handle each`() throws {
        let graph = try Fixture.composed("%TAG !e! x\n--- [!e!%C3%A9:a%20 b, !e!e%CC%81:a%20 c]\n")
        let text = try Fixture.written(graph)
        #expect(text == "%TAG !1! x%C3%A9:\n%TAG !2! xe%CC%81:\n---\n- !1!a%20 b\n- !2!a%20 c\n")
        #expect(try Fixture.composed(text) == graph)
    }

    @Test func `handles are declared anew in each document`() throws {
        let source = "%TAG !e! ta\n--- !e!a b\n...\n%TAG !e! u\n--- !e!a b\n--- !<x:a> b\n"
        let graphs = try YAML.Compose.graphs(from: YAML.Parse.events(source))
        let text = try YAML.Present.text(from: YAML.Serialize.stream(from: graphs))
        #expect(text == "%TAG !1! t\n--- !1!aa b\n...\n%TAG !1! u\n--- !1!a b\n--- !<x:a> b\n")
        #expect(try YAML.Compose.graphs(from: YAML.Parse.events(text)) == graphs)
    }

    static let duplicated: Set = ["2JQS", "X38W"]

    @Test(arguments: Suite.cases.filter { $0.events != nil && !duplicated.contains($0.id) })
    func `graphs of a case of yaml-test-suite are read back equal`(_ entry: Suite.Case) throws {
        let graphs = try YAML.Compose.graphs(from: YAML.Parse.events(entry.source))
        for collections in [YAML.Serialize.Collection.block, .flow] {
            let stream = try YAML.Serialize.stream(from: graphs, options: .init(collections: collections))
            let text = try YAML.Present.text(from: stream)
            #expect(try YAML.Compose.graphs(from: YAML.Parse.events(text)) == graphs, "\(text)")
        }
    }

    @Test func `depth has a bound`() throws {
        let graph = try Fixture.composed("[[a]]")
        #expect(try YAML.Serialize.stream(from: graph, limits: .init(depth: 2)).events.count == 9)
        #expect(throws: YAML.Serialize.Error.depthLimit) {
            _ = try YAML.Serialize.stream(from: graph, limits: .init(depth: 1))
        }
    }
}
