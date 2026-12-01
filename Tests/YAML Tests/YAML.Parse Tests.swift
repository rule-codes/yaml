import Testing
import YAML
import YAML_Standard

enum `YAML.Parse Tests` {}

extension `YAML.Parse Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }
}

extension `YAML.Parse Tests`.Test.Unit {
    @Test func `block mapping yields a block mapping of its keys and values`() throws {
        let events = try Fixture.events("a: 1\nb: two words\n")
        #expect(
            events == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL :1", "=VAL :b", "=VAL :two words", "-MAP",
                "-DOC", "-STR",
            ]
        )
    }

    @Test func `block sequence yields a block sequence of its entries`() throws {
        let events = try Fixture.events("- a\n- b c\n-\n- d\n")
        #expect(
            events == [
                "+STR", "+DOC", "+SEQ", "=VAL :a", "=VAL :b c", "=VAL :", "=VAL :d", "-SEQ", "-DOC",
                "-STR",
            ]
        )
    }

    @Test func `block collections nest in each other and hold flow collections`() throws {
        let source = """
            a:
              b:
                - c
                - d: e
                  f: [g, {h: i}]
              j: k
            l:
            - m
            - - n
              - o
            """
        #expect(
            try Fixture.graph(source)
                == #"{"a": {"b": ["c", {"d": "e", "f": ["g", {"h": "i"}]}], "j": "k"}, "l": ["m", ["n", "o"]]}"#
        )
    }

    @Test func `sequence is a mapping value at deeper or at the same indentation`() throws {
        #expect(try Fixture.graph("topics:\n  - a\n  - b\n") == #"{"topics": ["a", "b"]}"#)
        #expect(
            try Fixture.graph("topics:\n- a\n- b\nnext: c\n") == #"{"topics": ["a", "b"], "next": "c"}"#
        )
    }

    @Test func `plain scalar keeps spaces, colons and number signs that do not end it`() throws {
        let source = "url: http://example.org/a#b\ntime: 12:30\nnote: a b #comment\nlist: apple,linux\n"
        #expect(
            try Fixture.graph(source)
                == #"{"url": "http://example.org/a#b", "time": "12:30", "note": "a b", "list": "apple,linux"}"#
        )
    }

    @Test func `plain scalar folds over more indented lines`() throws {
        #expect(
            try Fixture.graph("a: one\n  two\n\n  three\nb: c\n") == #"{"a": "one two\nthree", "b": "c"}"#
        )
        #expect(try Fixture.graph("- one\n  two\n- three\n") == #"["one two", "three"]"#)
    }

    @Test func `comments and blank lines are skipped`() throws {
        let source = "# top\n\na: 1 # trailing\n\n  # indented\nb:\n  # inside\n  - 2\n\n# end"
        #expect(try Fixture.graph(source) == #"{"a": 1, "b": [2]}"#)
    }

    @Test func `key without a value has an empty plain scalar as its value`() throws {
        let events = try Fixture.events("a:\nb: # nothing\n")
        #expect(
            events == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL :", "=VAL :b", "=VAL :", "-MAP", "-DOC",
                "-STR",
            ]
        )
    }

    @Test func `quoted scalars keep indicators and are keys and values`() throws {
        let source = "a: \"x: y # z\"\nb: 'it''s'\n\"k k\": 'v'\n"
        let events = try Fixture.events(source)
        #expect(
            events == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL \"x: y # z", "=VAL :b", "=VAL 'it's",
                "=VAL \"k k", "=VAL 'v", "-MAP", "-DOC", "-STR",
            ]
        )
    }

    @Test func `double quoted scalar reads every escape of section 5 7 and folds lines`() throws {
        let events = try Fixture.events(#""\x41\u00E9\U0001F600\_\0 a\tb\/ \"c\" \\ one"# + "\n  two\\\n  three\"")
        #expect(
            events == [
                "+STR", "+DOC", "=VAL \"Aé😀\u{A0}\0 a\\tb/ \"c\" \\\\ one twothree", "-DOC", "-STR",
            ]
        )
    }

    @Test func `flow collections span lines and take pairs, empty values and a last comma`() throws {
        #expect(
            try Fixture.graph("a: [1,\n  2, ]\nb: {c: d,\n  e: , f}\n")
                == #"{"a": [1, 2], "b": {"c": "d", "e": null, "f": null}}"#
        )
        #expect(try Fixture.graph("[a: b, \"c\":d, e:f]") == #"[{"a": "b"}, {"c": "d"}, "e:f"]"#)
    }

    @Test func `anchor names a block node and an alias refers to it`() throws {
        let stream = try YAML.Parse.events("base: &b\n  x: 1\ncopy: *b\nname: &n value\n")
        let graph = try YAML.Compose.graph(from: stream)
        guard case .mapping(let entries) = graph[graph.root]?.kind else {
            Issue.record("Expected mapping root")
            return
        }
        #expect(entries[0].value == entries[1].value)
        #expect(graph[entries[0].value]?.tag == .mapping)
        #expect(graph[entries[2].value]?.kind == .scalar("value"))
    }

    @Test func `line breaks are LF, CR LF or CR`() throws {
        #expect(try Fixture.graph("a: 1\r\nb:\r\n  - c\r\n") == #"{"a": 1, "b": ["c"]}"#)
        #expect(try Fixture.graph("a: 1\rb: 2\r") == #"{"a": 1, "b": 2}"#)
    }

    @Test func `tab separates tokens and precedes flow nodes`() throws {
        #expect(try Fixture.graph("a:\tb\t# c\n") == #"{"a": "b"}"#)
        #expect(try Fixture.graph("-\ta\n") == #"["a"]"#)
        #expect(try Fixture.graph("a:\n \tb\n") == #"{"a": "b"}"#)
        #expect(try Fixture.graph("\t[a,\n\tb]\n") == #"["a", "b"]"#)
    }
}
