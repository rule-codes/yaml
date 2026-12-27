import Testing
import YAML

@Suite struct `YAML.Parse.Options Tests` {
    private func contents(_ source: String, _ options: YAML.Parse.Options) throws -> [String] {
        Fixture.contents(try YAML.Parse.events(source, options: options))
    }

    @Test(
        arguments: [
            ("a: [b,\nc\n]\n", ["a", "b", "c"]),
            ("a: {b: c\nd\n}\n", ["a", "b", "c d"]),
            ("a: \"b\nc\"\n", ["a", "b c"]),
            ("a: 'b\n\tc'\n", ["a", "b c"]),
        ]
    ) func `flow and quoted text continue at any indentation when allowed`(
        _ source: String,
        _ expected: [String]
    ) throws {
        #expect(throws: YAML.Parse.Error.self) { try YAML.Parse.events(source) }
        #expect(try contents(source, .init(continuation: .anywhere)) == expected)
    }

    @Test func `plain text of a block still ends at its indentation`() throws {
        #expect(try contents("a: b\nc: d\n", .init(continuation: .anywhere)) == ["a", "b", "c", "d"])
    }

    @Test(
        arguments: [
            ("\"a\"# b\n", ["a"]),
            ("[a,# b\nc]# d\n", ["a", "c"]),
            ("># b\n a\n", ["a\n"]),
        ]
    ) func `comment follows a token without a space when allowed`(
        _ source: String,
        _ expected: [String]
    ) throws {
        #expect(throws: YAML.Parse.Error.self) { try YAML.Parse.events(source) }
        #expect(try contents(source, .init(comment: .adjacent)) == expected)
    }

    @Test func `verbatim tag is any text when allowed, and never empty`() throws {
        let options = YAML.Parse.Options(verbatim: .text)
        #expect(throws: YAML.Parse.Error.self) { try YAML.Parse.events("!<a> b\n") }
        let events = try YAML.Parse.events("!<a> b\n", options: options).events
        let tags: [YAML.Tag] = events.compactMap { event in
            if case .scalar(_, _, let tag, _, _) = event { tag } else { nil }
        }
        #expect(tags == [.global("a")])
        #expect(throws: YAML.Parse.Error.self) { try YAML.Parse.events("!<> b\n", options: options) }
    }

    @Test func `verbatim tag taken as text is decoded`() throws {
        let events = try YAML.Parse.events("!<tag:a%20b> c\n", options: .init(verbatim: .text)).events
        #expect(events.contains { if case .scalar(_, _, .global("tag:a b"), _, _) = $0 { true } else { false } })
    }

    @Test func `anchor of a word ends before a colon`() throws {
        let words = YAML.Parse.Options(anchor: .word)
        #expect(try contents("- &a:\n    b: c\n- *a\n", words) == ["", "b", "c"])
        #expect(try contents("- &a:\n    b: c\n", .default) == ["b", "c"])
        #expect(throws: YAML.Parse.Error.self) { try YAML.Parse.events("&a.b c\n", options: words) }
        #expect(try contents("- &a_: b\n- *a_\n", words) == ["", "b"])
        #expect(try contents("- &a b\n- {*a: c, ? *a}\n", words) == ["b", "c", ""])
    }

    @Test func `number sign inside plain text stays text`() throws {
        #expect(try contents("a#b: c# d # e\n", .init(comment: .adjacent)) == ["a#b", "c# d"])
    }
}
