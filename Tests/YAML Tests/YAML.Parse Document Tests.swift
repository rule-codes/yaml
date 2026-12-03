import Testing
import YAML
import YAML_Org_YAML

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
}

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `marker is three characters at the start of a line before white space`() throws {
        #expect(try Fixture.graph("a: ---\nb: ...\n") == #"{"a": "---", "b": "..."}"#)
        #expect(try Fixture.graph("---a\n") == #""---a""#)
        #expect(try Fixture.graph("- ---\n- ...\n") == #"["---", "..."]"#)
        #expect(try Fixture.graph("a:\n  ---\n") == #"{"a": "---"}"#)
    }

    @Test func `second document throws unsupported at its first line`() {
        #expect(Fixture.refusal("a: 1\n---\nb: 2\n") == "unsupported(document) 2:1")
        #expect(Fixture.refusal("---\na\n---\nb\n") == "unsupported(document) 3:1")
        #expect(Fixture.refusal("a\n...\nb\n") == "unsupported(document) 3:1")
        #expect(Fixture.refusal("a\n...\n%YAML 1.2\n---\nb\n") == "unsupported(document) 3:1")
        #expect(Fixture.refusal("---\n---\n") == "unsupported(document) 2:1")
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
}
