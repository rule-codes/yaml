import Testing
import YAML

extension `YAML.Parse Tests`.Test.Unit {
    @Test func `explicit key takes any node, and its value may be left out`() throws {
        #expect(try Fixture.graph("? a\n: b\n? c\nd: e\n") == #"{"a": "b", "c": null, "d": "e"}"#)
        #expect(try Fixture.graph("? - a\n  - b\n: - c\n") == #"{["a", "b"]: ["c"]}"#)
        #expect(try Fixture.graph("?\n- a\n:\n- b\n") == #"{["a"]: ["b"]}"#)
        #expect(try Fixture.graph("? a: b\n  c: d\n: e: f\n") == #"{{"a": "b", "c": "d"}: {"e": "f"}}"#)
        #expect(try Fixture.graph("? |\n  a\n  b\n: c\n") == #"{"a\nb\n": "c"}"#)
        #expect(try Fixture.graph("? a\n  b\n") == #"{"a b": null}"#)
    }

    @Test func `flow collection takes explicit pairs and collections as keys`() throws {
        #expect(try Fixture.graph("[? a : b, ? c, ? : d]") == #"[{"a": "b"}, {"c": null}, {null: "d"}]"#)
        #expect(try Fixture.graph("{? a\n b : c, ? , [d]: e, {f: g}:h}") == #"{"a b": "c", null: null, ["d"]: "e", {"f": "g"}: "h"}"#)
        #expect(try Fixture.graph("[a, b]: c\n") == #"{["a", "b"]: "c"}"#)
    }

    @Test func `flow mapping key and its colon can stand on two lines`() throws {
        #expect(try Fixture.graph("{a\n b\n : c, \"d\" # note\n :e}") == #"{"a b": "c", "d": "e"}"#)
    }
}

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `implicit key takes at most 1024 characters`() throws {
        let key = String(repeating: "a", count: 1024)
        #expect(try Fixture.events(key + ": b\n").count == 8)
        #expect(Fixture.refusal(key + "a: b\n") == "keyLimit 1:1")
        #expect(Fixture.refusal("[" + key + "a: b]") == "keyLimit 1:2")
        #expect(Fixture.refusal("c: d\n" + key + "a: b\n") == "keyLimit 2:1")
        #expect(try Fixture.events("c: d\n? " + key + "a\n: b\n").count == 10)
    }

    @Test func `implicit key of a flow pair stands on one line`() {
        #expect(Fixture.refusal("[a\n b: c]") == "unexpectedCharacter(:) 2:3")
        #expect(Fixture.refusal("[\"a\"\n :b]") == "unexpectedCharacter(:) 2:2")
    }

    @Test func `explicit key or value behind a tab or out of place throws`() {
        #expect(Fixture.refusal("?\t- a\n") == "tabIndentation 1:3")
        #expect(Fixture.refusal("? a\n:\tb: c\n") == "tabIndentation 2:3")
        #expect(Fixture.refusal("a: ? b\n") == "unexpectedCharacter(?) 1:4")
        #expect(Fixture.refusal("[?]") == "unexpectedCharacter(?) 1:2")
    }

    @Test func `combining character does not hide an indicator`() throws {
        #expect(try Fixture.graph("'\u{301}': \"\u{301}\"\n") == "{\"\u{301}\": \"\u{301}\"}")
    }

    @Test func `character outside the printable set throws, in quotes only below a space`() throws {
        #expect(Fixture.refusal("a\u{07}") == "unexpectedCharacter(\u{07}) 1:2")
        #expect(Fixture.refusal("# \u{7F}") == "unexpectedCharacter(\u{7F}) 1:3")
        #expect(Fixture.refusal("'\u{1F}'") == "unexpectedCharacter(\u{1F}) 1:2")
        #expect(Fixture.refusal("'\u{07}'") == "unexpectedCharacter(\u{07}) 1:2")
        #expect(try Fixture.graph("'\u{7F}'") == "\"\u{7F}\"")
    }

    @Test func `double quoted scalar that stops or holds no character throws at its place`() throws {
        #expect(Fixture.refusal("\"a\\") == "unexpectedEnd 1:4")
        #expect(Fixture.refusal("\"\\x4") == "unexpectedEnd 1:5")
        #expect(Fixture.refusal("\"\\x4g\"") == "unexpectedCharacter(g) 1:5")
        #expect(Fixture.refusal("\"\\uD800\"") == "unexpectedCharacter(\") 1:8")
        #expect(Fixture.refusal("\"\\U00110000\"") == "unexpectedCharacter(\") 1:12")
        #expect(try Fixture.graph("\"a\\\n\n \n  b\"") == #""a\n\nb""#)
    }

    @Test func `node that stops before its content throws at its place`() {
        #expect(Fixture.refusal("[&a") == "unexpectedEnd 1:4")
        #expect(Fixture.refusal("& a") == "unexpectedCharacter( ) 1:2")
        #expect(Fixture.refusal("&a x\n--- *]") == "unexpectedCharacter(]) 2:6")
        #expect(Fixture.refusal("*a]") == "unexpectedCharacter(]) 1:3")
    }

    @Test func `escaped line break keeps the empty lines after it`() throws {
        #expect(try Fixture.graph("\"a\\\n\n  b\"") == #""a\nb""#)
        #expect(try Fixture.graph("\"a \\\n  b\"") == #""a b""#)
        #expect(Fixture.refusal("a: \"b\\\nc\"") == "invalidIndentation 2:1")
        #expect(Fixture.refusal("a: \"b\\\n\nc\"") == "invalidIndentation 3:1")
    }
}
