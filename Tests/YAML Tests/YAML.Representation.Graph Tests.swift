import Testing
import YAML

enum `YAML.Representation.Graph Tests` {}

extension `YAML.Representation.Graph Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}

        @Test func `builder preserves a self cycle`() throws {
            var builder = YAML.Representation.Graph.Builder()
            let root = builder.reserve()
            try builder.define(root, as: .init(tag: .sequence, kind: .sequence([root])))
            let graph = try builder.finalize(root: root)
            #expect(graph[root]?.kind == .sequence([root]))
        }

        @Test func `builder preserves shared identity`() throws {
            var builder = YAML.Representation.Graph.Builder()
            let root = builder.reserve()
            let child = builder.reserve()
            try builder.define(root, as: .init(tag: .sequence, kind: .sequence([child, child])))
            try builder.define(child, as: .init(tag: .string, kind: .scalar("value")))
            let graph = try builder.finalize(root: root)
            #expect(graph[root]?.kind == .sequence([child, child]))
        }

        @Test func `builder rejects an incomplete node`() throws {
            var builder = YAML.Representation.Graph.Builder()
            let root = builder.reserve()
            #expect(throws: YAML.Representation.Graph.Error.incompleteNode(root)) {
                _ = try builder.finalize(root: root)
            }
        }

        private static func scalar(_ text: String) -> YAML.Representation.Node {
            .init(tag: .string, kind: .scalar(text))
        }

        private static func mapping(_ pairs: [(String, String)]) throws -> YAML.Representation.Graph {
            var builder = YAML.Representation.Graph.Builder()
            let root = builder.reserve()
            var entries: [YAML.Representation.Mapping.Entry] = []
            for (key, value) in pairs {
                let first = builder.reserve()
                let second = builder.reserve()
                try builder.define(first, as: scalar(key))
                try builder.define(second, as: scalar(value))
                entries.append(.init(key: first, value: second))
            }
            try builder.define(root, as: .init(tag: .mapping, kind: .mapping(entries)))
            return try builder.finalize(root: root)
        }

        @Test
        func `mappings written in another order are equal and hash alike`() throws {
            let one = try Self.mapping([("a", "1"), ("b", "2")])
            let other = try Self.mapping([("b", "2"), ("a", "1")])
            #expect(one == other)
            #expect(one.hashValue == other.hashValue)
        }

        @Test
        func `mappings with other values are unequal`() throws {
            let one = try Self.mapping([("a", "1"), ("b", "2")])
            let other = try Self.mapping([("a", "2"), ("b", "1")])
            #expect(one != other)
        }

        @Test
        func `the same node identifiers over other content are unequal`() throws {
            let one = try Self.mapping([("a", "1")])
            let other = try Self.mapping([("a", "2")])
            #expect(one != other)
        }

        @Test(
            arguments: [
                ("a: 1", "b: 1", false), ("[a]: 1", "[b]: 1", false), ("[a]: 1", "[a]: 1", true),
                ("[a]: 1", "[a]: 2", false), ("[a]", "[a, b]", false), ("[a, b]", "[a, c]", false),
                ("a: 1", "{a: 1, b: 2}", false), ("a", "'a'", true), ("1", "'1'", false),
                ("!x a", "!x [a]", false), ("!x [a]", "!x {a: a}", false),
                ("? {a: 1}\n: b\n? {a: 2}\n: c", "? {a: 2}\n: c\n? {a: 1}\n: b", true),
                ("&r [*r, a]", "&r [*r, b]", false),
                ("? [&u a]\n: *u\n? [b]\n: z", "? [&v b]\n: z\n? [a]\n: *v", false),
            ]
        )
        func `graphs are equal when their content is`(_ one: String, _ other: String, _ isEqual: Bool) throws {
            let first = try Fixture.composed(one)
            let second = try Fixture.composed(other)
            #expect((first == second) == isEqual)
            #expect((second == first) == isEqual)
            #expect(first == first)
            if isEqual { #expect(first.hashValue == second.hashValue) }
        }

        @Test
        func `keys of one tag and another kind are distinct`() throws {
            #expect(try Fixture.graph("? !x a\n: 1\n? !x [a]\n: 2\n? !x {a: a}\n: 3\n").hasPrefix("{"))
        }

        @Test
        func `an identifier outside the graph has no node`() throws {
            var other = YAML.Representation.Graph.Builder()
            _ = other.reserve()
            let outside = other.reserve()
            var builder = YAML.Representation.Graph.Builder()
            let root = builder.reserve()
            try builder.define(root, as: Self.scalar("a"))
            let graph = try builder.finalize(root: root)
            #expect(graph[outside] == nil)
            #expect(graph[root] == Self.scalar("a"))
        }

        @Test
        func `a sequence that holds itself equals its copy`() throws {
            func cycle() throws -> YAML.Representation.Graph {
                var builder = YAML.Representation.Graph.Builder()
                let root = builder.reserve()
                try builder.define(root, as: .init(tag: .sequence, kind: .sequence([root])))
                return try builder.finalize(root: root)
            }
            #expect(try cycle() == cycle())
        }
    }
}
