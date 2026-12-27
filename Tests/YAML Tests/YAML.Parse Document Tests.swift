import Lexer
import Testing
import YAML

extension `YAML.Parse Tests`.Test.Unit {
    @Test func `document markers make the document start and end explicit`() throws {
        #expect(
            try Fixture.events("---\na: 1\n...\n") == [
                "+STR", "+DOC ---", "+MAP", "=VAL :a", "=VAL :1", "-MAP", "-DOC ...", "-STR",
            ]
        )
        #expect(try Fixture.events("- a\n...\n") == ["+STR", "+DOC", "+SEQ", "=VAL :a", "-SEQ", "-DOC ...", "-STR"])
        #expect(try Fixture.events("--- # note\n- a\n") == ["+STR", "+DOC ---", "+SEQ", "=VAL :a", "-SEQ", "-DOC", "-STR"])
        #expect(try Fixture.events("a\n") == ["+STR", "+DOC", "=VAL :a", "-DOC", "-STR"])
    }

    @Test func `scalar or flow collection follows the start marker on its line`() throws {
        #expect(try Fixture.events("--- text\n") == ["+STR", "+DOC ---", "=VAL :text", "-DOC", "-STR"])
        #expect(try Fixture.graph("--- [a, b]\n...\n") == #"["a", "b"]"#)
        #expect(try Fixture.graph("--- \"a\"\n") == #""a""#)
    }

    @Test func `start marker alone is a document whose root is an empty scalar`() throws {
        #expect(try Fixture.events("---\n") == ["+STR", "+DOC ---", "=VAL :", "-DOC", "-STR"])
        #expect(try Fixture.events("---\n...\n") == ["+STR", "+DOC ---", "=VAL :", "-DOC ...", "-STR"])
        #expect(try Fixture.events("--- # only a comment\n") == ["+STR", "+DOC ---", "=VAL :", "-DOC", "-STR"])
        #expect(try Fixture.graph("---") == "null")
    }

    @Test func `end marker ends an open value and every open collection`() throws {
        #expect(try Fixture.graph("a:\n  b:\n...\n") == #"{"a": {"b": null}}"#)
        #expect(try Fixture.graph("---\na:\n- b\n-\n...\n# after\n") == #"{"a": ["b", null]}"#)
        #expect(try Fixture.graph("a: b\n  c\n...\n") == #"{"a": "b c"}"#)
    }

    @Test func `end marker without a document leaves the stream empty`() throws {
        #expect(try Fixture.events("...\n") == ["+STR", "-STR"])
        #expect(try Fixture.events("# note\n...\n...\n") == ["+STR", "-STR"])
    }

    @Test func `byte order mark before the document is skipped`() throws {
        #expect(try Fixture.graph("\u{FEFF}--- a\n") == #""a""#)
    }

    @Test func `start marker ends a document and begins the next`() throws {
        #expect(
            try Fixture.events("a: 1\n---\nb\n") == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL :1", "-MAP", "-DOC", "+DOC ---", "=VAL :b",
                "-DOC", "-STR",
            ]
        )
        #expect(try Fixture.graphs("---\na\n---\nb\n") == [#""a""#, #""b""#])
        #expect(try Fixture.graphs("---\n---\n") == ["null", "null"])
        #expect(try Fixture.graphs("--- |\n a\n--- >\n b\n") == [#""a\n""#, #""b\n""#])
        #expect(try Fixture.graphs("") == [])
    }

    @Test func `directives open a document after the start of the stream or an end marker`() throws {
        let source = "%YAML 1.2 # note\n%TAG !e! tag:e.org:\n%NEW a  b\n---\na\n...\n%YAML 1.1\n--- b\n"
        let starts = try YAML.Parse.events(source).events.compactMap { event in
            if case .documentStart(_, let directives, _) = event { directives } else { nil }
        }
        #expect(starts.count == 2)
        #expect(
            starts.first == [
                .version(.version12), .tag(handle: "!e!", prefix: "tag:e.org:"),
                .reserved(name: "NEW", parameters: ["a", "b"]),
            ]
        )
        guard case .version(let version)? = starts.last?.first else {
            Issue.record("Expected a version")
            return
        }
        #expect(version.minor == 1)
    }

    @Test func `byte order mark can stand before each document`() throws {
        #expect(try Fixture.graphs("a\n\u{FEFF}---\nb\n...\n\u{FEFF}# note\nc\n") == [#""a""#, #""b""#, #""c""#])
    }
}

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `marker is three characters at the start of a line before white space`() throws {
        #expect(try Fixture.graph("a: ---\nb: ...\n") == #"{"a": "---", "b": "..."}"#)
        #expect(try Fixture.graph("---a\n") == #""---a""#)
        #expect(try Fixture.graph("- ---\n- ...\n") == #"["---", "..."]"#)
        #expect(try Fixture.graph("a:\n  ---\n") == #"{"a": "---"}"#)
    }

    @Test func `document without a start marker follows only an end marker`() throws {
        #expect(Fixture.refusal("- a\nb: 1\n") == "trailingContent 2:1")
        #expect(try Fixture.graphs("- a\n...\nb: 1\n") == [#"["a"]"#, #"{"b": 1}"#])
    }

    @Test func `block collection on the line of the start marker throws`() {
        #expect(Fixture.refusal("--- a: b\n") == "unexpectedCharacter(:) 1:6")
        #expect(Fixture.refusal("--- - a\n") == "unexpectedCharacter(-) 1:5")
    }

    @Test func `content on the line of the end marker throws`() throws {
        #expect(Fixture.refusal("a\n... b\n") == "unexpectedCharacter(b) 2:5")
        #expect(try Fixture.graph("a\n... # note\n") == #""a""#)
    }

    @Test func `marker inside a quoted scalar or a flow collection throws`() {
        #expect(Fixture.refusal("\"a\n---\nb\"\n") == "unexpectedCharacter(-) 2:1")
        #expect(Fixture.refusal("'a\n...\nb'\n") == "unexpectedCharacter(.) 2:1")
        #expect(Fixture.refusal("[a,\n---\n]\n") == "unexpectedCharacter(-) 2:1")
    }

    @Test func `directive that is wrong or out of place throws with its position`() {
        #expect(Fixture.refusal("%YAML 1.2\n") == "unexpectedEnd 2:1")
        #expect(Fixture.refusal("%YAML 1.2\na\n") == "unexpectedCharacter(a) 2:1")
        #expect(Fixture.refusal("%YAML 2.0\n---\n") == "unsupportedVersion(2.0) 1:7")
        #expect(Fixture.refusal("%YAML 1\n---\n") == "unexpectedCharacter(\n) 1:8")
        #expect(Fixture.refusal("%YAML 1.2 b\n---\n") == "unexpectedCharacter(b) 1:11")
        #expect(Fixture.refusal("%YAML 1.99999999999999999999\n---\n") == "unexpectedCharacter(9) 1:28")
        #expect(Fixture.refusal("% a\n---\n") == "unexpectedCharacter( ) 1:2")
        #expect(Fixture.refusal("%TAG !e tag:e\n---\n") == "unexpectedCharacter( ) 1:8")
        #expect(Fixture.refusal("%TAG !e! ,\n---\n") == "unexpectedCharacter(,) 1:10")
        #expect(Fixture.refusal("- a\n%YAML 1.2\n---\n") == "trailingContent 2:1")
    }

    @Test func `handle holds only for the document that declares it`() {
        #expect(Fixture.refusal("%TAG !e! x:\n--- !e!a b\n--- !e!a b\n") == "undefinedHandle(!e!) 3:5")
    }

    @Test func `byte order mark inside a node throws`() {
        #expect(Fixture.refusal("a: b\u{FEFF}\n") == "unexpectedCharacter(\u{FEFF}) 1:5")
        #expect(Fixture.refusal("[a,\n\u{FEFF}b]") == "unexpectedCharacter(\u{FEFF}) 2:1")
    }

    @Test func `end of a document is marked after its end marker and what follows it`() throws {
        let events = try YAML.Parse.events("a\n... # note\n\nb\n").events
        guard case .documentEnd(explicit: true, let mark) = events[3] else {
            Issue.record("Expected the end of a document")
            return
        }
        #expect(String(describing: mark.location) == "4:1")
        #expect(Fixture.refusal("...\n... a\n") == "unexpectedCharacter(a) 2:5")
    }

    @Test func `version that is no number and tag directive without its parts throw at their place`() {
        #expect(Fixture.refusal("%YAML a\n---\n") == "unexpectedCharacter(a) 1:7")
        #expect(Fixture.refusal("%YAML 1.:\n---\n") == "unexpectedCharacter(:) 1:9")
        #expect(Fixture.refusal("%YAML 1./\n---\n") == "unexpectedCharacter(/) 1:9")
        #expect(Fixture.refusal("%TAG e x:\n---\n") == "unexpectedCharacter(e) 1:6")
        #expect(Fixture.refusal("%TAG !e!x x:\n---\n") == "unexpectedCharacter(x) 1:9")
        #expect(Fixture.refusal("%TAG ! x\"\n---\n") == "unexpectedCharacter(\") 1:9")
        #expect(Fixture.refusal("%TAG ! x%4\n---\n") == "invalidTag 1:8")
    }

    @Test func `version takes the largest number and none above it`() throws {
        let start = try YAML.Parse.events("%YAML 1.18446744073709551615\n--- a\n").events[1]
        guard case .documentStart(_, let directives, _) = start, case .version(let version)? = directives.first else {
            Issue.record("Expected a version")
            return
        }
        #expect(version.minor == .max)
        #expect(Fixture.refusal("%YAML 1.18446744073709551616\n---\n") == "unexpectedCharacter(6) 1:28")
    }
}
