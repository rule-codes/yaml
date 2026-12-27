import Testing
import YAML

@Suite
struct `YAML.Present Tests` {
    static let options: [YAML.Present.Options] = [
        .default,
        .init(width: nil),
        .init(indentation: 1, width: 0, ending: .carriageReturnLineFeed),
        .init(indentation: 9, width: 12, ending: .carriageReturn),
    ]

    @Test(arguments: Suite.cases.filter { $0.events != nil })
    func `text of a case of yaml-test-suite gives equal events again`(_ entry: Suite.Case) throws {
        let stream = try YAML.Parse.events(entry.source)
        for options in Self.options {
            let text = try YAML.Present.text(from: stream, options: options)
            #expect(try Fixture.unmarked(YAML.Parse.events(text)) == Fixture.unmarked(stream), "\(text)")
        }
    }

    @Test func `block and flow collections nest`() throws {
        #expect(
            try Fixture.rewritten("a:\n    - b\n    -   - {c: d, e: [ ]}\n    - f: g\n      h:\n")
                == "a:\n  - b\n  - - {c: d, e: []}\n  - f: g\n    h:\n"
        )
        let nested = Fixture.sequence(Fixture.sequence([Fixture.scalar("a")]), .flow)
        #expect(try YAML.Present.text(from: Fixture.document(nested)) == "[[a]]\n")
        #expect(try YAML.Present.text(from: Fixture.document(Fixture.mapping([]))) == "{}\n")
    }

    @Test func `key that cannot stand on one line is written with an indicator`() throws {
        #expect(try Fixture.rewritten("? - a\n: b\n") == "? - a\n: b\n")
        #expect(try Fixture.rewritten("? |\n  a\n: - b\n") == "? |\n  a\n: - b\n")
        #expect(try Fixture.rewritten("? [a, b]\n: c\n") == "[a, b]: c\n")
        #expect(try Fixture.rewritten("? 'a\n\n  b'\n: c\n") == "? 'a\n\n  b'\n: c\n")
        #expect(try Fixture.rewritten("\"a\\nb\": c\n") == "\"a\\nb\": c\n")
        #expect(try Fixture.rewritten("- a: b\n") == "- a: b\n")
        #expect(try Fixture.rewritten("- &x a\n- ? [[], {b: *x}]\n  : c\n- *x : d\n") == "- &x a\n- [[], {b: *x}]: c\n- *x : d\n")
        let items = Array(repeating: Fixture.scalar("", .singleQuoted), count: 340)
        let counted = Fixture.mapping(Fixture.sequence(items, .flow) + [Fixture.scalar("b")])
        #expect(try YAML.Present.text(from: Fixture.document(counted)).hasPrefix("? ['', ''"))
        let empties = Fixture.mapping(
            Fixture.sequence(Array(repeating: Fixture.sequence([]), count: 600).flatMap(\.self), .flow) + [Fixture.scalar("b")]
        )
        #expect(try YAML.Present.text(from: Fixture.document(empties)).hasPrefix("? [[], []"))
        let long = String(repeating: "a", count: 1023)
        #expect(try Fixture.rewritten("? \(long)\n: b\n") == "\(long): b\n")
        #expect(try Fixture.rewritten("? \(long)a\n: b\n") == "? \(long)a\n: b\n")
        let wide = String(repeating: "é", count: 511)
        #expect(try Fixture.rewritten("? a\(wide)\n: b\n") == "a\(wide): b\n")
        #expect(try Fixture.rewritten("? \(wide)é\n: b\n") == "? \(wide)é\n: b\n")
        let escaped = Fixture.mapping([
            Fixture.scalar(String(repeating: "\u{1}", count: 300), .doubleQuoted), Fixture.scalar("b"),
        ])
        #expect(try YAML.Present.text(from: Fixture.document(escaped)).hasPrefix("? \"\\x01"))
    }

    @Test(
        arguments: [
            ("a", .plain, "a\n"),
            ("a: b", .plain, "'a: b'\n"),
            ("- a", .plain, "'- a'\n"),
            ("-", .plain, "'-'\n"),
            ("a:", .plain, "'a:'\n"),
            ("a #b", .plain, "'a #b'\n"),
            ("--- a", .plain, "'--- a'\n"),
            (" a", .plain, "' a'\n"),
            ("it's", .singleQuoted, "'it''s'\n"),
            ("a\nb", .singleQuoted, "'a\n\n  b'\n"),
            ("a\n'b\n", .singleQuoted, "'a\n\n  ''b\n\n  '\n"),
            ("a \nb", .singleQuoted, "\"a \\nb\"\n"),
            ("a\nb", .doubleQuoted, "\"a\\nb\"\n"),
            ("a\nb\n", .literal, "|\n  a\n  b\n"),
            ("a", .literal, "|-\n  a\n"),
            ("a\n\n", .literal, "|+\n  a\n\n"),
            ("\n", .literal, "|+\n\n"),
            ("", .literal, "|-\n"),
            (" a\nb", .literal, "|2-\n   a\n  b\n"),
            ("\u{7}\n", .literal, "\"\\a\\n\"\n"),
            ("a\nb\n c\nd\n", .folded, ">\n  a\n\n  b\n   c\n  d\n"),
        ] as [(String, YAML.Presentation.Style, String)]
    )
    func `style that cannot hold the text gives way`(
        _ content: String,
        _ style: YAML.Presentation.Style,
        _ expected: String
    ) throws {
        let text = try YAML.Present.text(from: Fixture.document([Fixture.scalar(content, style)]))
        #expect(text == expected)
        #expect(try Fixture.contents(YAML.Parse.events(text)) == [content])
    }

    @Test func `block scalar in a flow collection is quoted`() throws {
        let items = Fixture.sequence([Fixture.scalar("a\nb", .literal), Fixture.scalar("a, b")], .flow)
        #expect(try YAML.Present.text(from: Fixture.document(items)) == "[\"a\\nb\", 'a, b']\n")
    }

    @Test func `tags take the longest handle that fits`() throws {
        let source = "%TAG ! tag:a.org,1:\n%TAG !e! tag:a.org,1:e/\n--- [!x 1, !e!y%21 2, !!int 3, !<!z> 4]\n"
        #expect(try Fixture.rewritten(source) == source)
        let local = Fixture.sequence([
            Fixture.scalar("1", tag: .local("!a b[")), Fixture.scalar("2", tag: .global("urn:x")),
        ])
        #expect(try YAML.Present.text(from: Fixture.document(local)) == "- !a%20b%5B 1\n- !<urn:x> 2\n")
        let control = Fixture.scalar("1", tag: .local("!\u{F}\u{10}"))
        #expect(try YAML.Present.text(from: Fixture.document([control])) == "!%0F%10 1\n")
    }

    @Test func `directives open their document`() throws {
        let source = "%YAML 1.2\n%TAG !e! !e%25-\n%OTHER a b\n---\na: b\n"
        #expect(try Fixture.rewritten(source) == source)
    }

    @Test func `documents are kept apart by their markers`() throws {
        #expect(try Fixture.rewritten("a\n---\nb\n...\nc\n") == "a\n--- b\n...\nc\n")
        let empty = Fixture.document([Fixture.scalar("")])
        #expect(try YAML.Present.text(from: empty) == "---\n")
        let events = [Fixture.document([Fixture.scalar("a")]), Fixture.document([Fixture.scalar("b")])]
            .flatMap { $0.events.dropFirst().dropLast() }
        let stream = YAML.Serialization.Stream(
            events: [.streamStart(Fixture.mark)] + events + [.streamEnd(Fixture.mark)]
        )
        #expect(try YAML.Present.text(from: stream) == "a\n--- b\n")
    }

    @Test func `document with directives ends the one before it`() throws {
        let start = YAML.Serialization.Event.documentStart(
            explicit: true,
            directives: [.version(.version12)],
            mark: Fixture.mark
        )
        var events = Fixture.document([Fixture.scalar("a")]).events
        events.insert(
            contentsOf: [start, Fixture.scalar("b"), .documentEnd(explicit: false, mark: Fixture.mark)],
            at: 4
        )
        #expect(try YAML.Present.text(from: .init(events: events)) == "a\n...\n%YAML 1.2\n--- b\n")
    }

    @Test func `options set indentation, line break and markers`() throws {
        let source = "a:\n  b: |\n    c\n"
        #expect(try Fixture.rewritten(source, .init(indentation: 4)) == "a:\n    b: |\n        c\n")
        #expect(
            try Fixture.rewritten(source, .init(ending: .carriageReturnLineFeed))
                == "a:\r\n  b: |\r\n    c\r\n"
        )
        #expect(try Fixture.rewritten(source, .init(ending: .carriageReturn)) == "a:\r  b: |\r    c\r")
        #expect(try Fixture.rewritten("a", .init(start: .always, end: .always)) == "--- a\n...\n")
    }

    @Test func `preferred width folds at spaces and after commas`() throws {
        let options = YAML.Present.Options(width: 8)
        #expect(try Fixture.rewritten("aaaa bbbb cccc", options) == "aaaa\n  bbbb\n  cccc\n")
        #expect(try Fixture.rewritten("\"aaaa  bbbb cccc\"", options) == "\"aaaa  bbbb\n  cccc\"\n")
        #expect(try Fixture.rewritten(">\n  aaaa bbbb\n", options) == ">\n  aaaa\n  bbbb\n")
        #expect(try Fixture.rewritten("aaaa bbb cc", options) == "aaaa bbb\n  cc\n")
        #expect(try Fixture.rewritten("\"aaaa bbbb \"", options) == "\"aaaa\n  bbbb \"\n")
        #expect(try Fixture.rewritten("\" aaaaaaaa\"", options) == "\" aaaaaaaa\"\n")
        #expect(try Fixture.rewritten("\"aaaaaaaa \"", options) == "\"aaaaaaaa \"\n")
        #expect(try Fixture.rewritten(">\n  aaaa bbb\n   cccc dddd\n  eeee ffff\n", options) == ">\n  aaaa\n  bbb\n   cccc dddd\n  eeee\n  ffff\n")
        #expect(try Fixture.rewritten("|\n  aaaa bbbb\n", options) == "|\n  aaaa bbbb\n")
        #expect(try Fixture.rewritten("[aaa, bbb, ccc]", options) == "[aaa, bbb,\n  ccc]\n")
        #expect(try Fixture.rewritten("aaaa bbbb cccc: d", options) == "aaaa bbbb cccc: d\n")
        #expect(try Fixture.rewritten("aaaa bbbb cccc", .init(width: nil)) == "aaaa bbbb cccc\n")
    }

    @Test func `characters that are not printable are escaped`() throws {
        let content = "\0\u{7}\u{8}\t\u{B}\u{C}\r\u{1B}\"\\\u{1}\u{7F}\u{85}\u{2028}\u{2029}\u{FEFF}\u{FFFF}\u{1F600}"
        let text = try YAML.Present.text(from: Fixture.document([Fixture.scalar(content)]))
        #expect(text == #""\0\a\b\t\v\f\r\e\"\\\x01\x7F\N\L\P\uFEFF\uFFFF"# + "\u{1F600}\"\n")
        #expect(try Fixture.contents(YAML.Parse.events(text)) == [content])
    }
}
