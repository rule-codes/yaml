import Testing
import YAML
import YAML_Standard

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `empty input and input of only comments hold no document`() throws {
        #expect(try Fixture.events("") == ["+STR", "-STR"])
        #expect(try Fixture.events("\n\n") == ["+STR", "-STR"])
        #expect(try Fixture.events("# one\n\n  # two\n") == ["+STR", "-STR"])
        #expect(throws: Fixture.Error.compose(.empty)) {
            _ = try Fixture.graph("# one\n")
        }
    }

    @Test func `tab as indentation of a block collection throws`() {
        #expect(Fixture.refusal("a:\n\tb: 1\n") == "tabIndentation 2:2")
        #expect(Fixture.refusal("\t- a\n") == "tabIndentation 1:2")
        #expect(Fixture.refusal("a:\n  b: 1\n\tc: 2\n") == "tabIndentation 3:2")
        #expect(Fixture.refusal("-\t- a\n") == "tabIndentation 1:3")
    }

    @Test func `entry indented between two levels throws`() {
        #expect(Fixture.refusal("a:\n    b: 1\n  c: 2\n") == "invalidIndentation 3:3")
        #expect(Fixture.refusal("-  a: 1\n  b: 2\n") == "invalidIndentation 2:3")
    }

    @Test func `block collection on the line of a mapping value throws`() {
        #expect(Fixture.refusal("a: b: c\n") == "unexpectedCharacter(:) 1:5")
        #expect(Fixture.refusal("a: - b\n") == "unexpectedCharacter(-) 1:4")
        #expect(Fixture.refusal("a\nb: c\n") == "unexpectedCharacter(:) 2:2")
        #expect(Fixture.refusal("a: 1\n b: 2\n") == "unexpectedCharacter(:) 2:3")
    }

    @Test func `content after the root node throws trailingContent`() {
        #expect(Fixture.refusal("- a\nb: c\n") == "trailingContent 2:1")
        #expect(Fixture.refusal("[a]\n[b]\n") == "trailingContent 2:1")
    }

    @Test func `mapping entry that is not a key throws`() {
        #expect(Fixture.refusal("a: 1\n- b\n") == "unexpectedCharacter(-) 2:1")
        #expect(Fixture.refusal("a: 1\nb\n") == "unexpectedCharacter(\n) 2:2")
        #expect(Fixture.refusal("a: \"b\" c\n") == "unexpectedCharacter(c) 1:8")
    }

    @Test func `comment needs white space before its number sign`() {
        #expect(Fixture.refusal("a: \"b\"# c\n") == "unexpectedCharacter(#) 1:7")
        #expect(Fixture.refusal("[a, b]#c\n") == "unexpectedCharacter(#) 1:7")
    }

    @Test func `unterminated quoted scalar and flow collection throw unexpectedEnd`() {
        #expect(Fixture.refusal("a: \"b") == "unexpectedEnd 1:6")
        #expect(Fixture.refusal("a: 'b\n") == "unexpectedEnd 2:1")
        #expect(Fixture.refusal("[a, b") == "unexpectedEnd 1:6")
        #expect(Fixture.refusal("{a: b,") == "unexpectedEnd 1:7")
    }

    @Test func `flow and quoted lines indented no deeper than their block parent throw`() {
        #expect(Fixture.refusal("a: [1,\n2]\n") == "invalidIndentation 2:1")
        #expect(Fixture.refusal("a: \"b\nc\"\n") == "invalidIndentation 2:1")
        #expect(Fixture.refusal("- {a: b,\nc: d}\n") == "invalidIndentation 2:1")
    }

    @Test func `tags, directives and complex keys throw unsupported with their position`() {
        #expect(Fixture.refusal("a: !!str b\n") == "unsupported(tag) 1:4")
        #expect(Fixture.refusal("? a\n: b\n") == "unsupported(key) 1:1")
        #expect(Fixture.refusal("[? a]") == "unsupported(key) 1:2")
        #expect(Fixture.refusal("%YAML 1.2\n---\na\n") == "unsupported(directive) 1:1")
    }

    @Test func `unknown escape throws at the escaped character`() {
        #expect(Fixture.refusal(#""a\qb""#) == "unexpectedCharacter(q) 1:4")
    }

    @Test func `empty key is an empty plain scalar`() throws {
        #expect(try Fixture.graph(": a\n") == #"{null: "a"}"#)
        #expect(try Fixture.graph("[: a]") == #"[{null: "a"}]"#)
    }
}
