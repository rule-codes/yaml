import Testing
import YAML

extension `YAML.Parse Tests`.Test.Unit {
    @Test func `literal scalar keeps its line breaks and deeper indentation`() throws {
        let events = try Fixture.events("a: |\n  one\n   two\n\n  three\nb: c\n")
        #expect(
            events == [
                "+STR", "+DOC", "+MAP", "=VAL :a", "=VAL |one\\n two\\n\\nthree\\n", "=VAL :b", "=VAL :c",
                "-MAP", "-DOC", "-STR",
            ]
        )
    }

    @Test func `folded scalar joins lines and keeps breaks around deeper lines`() throws {
        #expect(
            try Fixture.events("a: >\n  one\n  two\n\n  three\n   more\n  four\n")[4]
                == "=VAL >one two\\nthree\\n more\\nfour\\n"
        )
        let example =
            ">\n\n folded\n line\n\n next\n line\n   * bullet\n\n   * list\n   * lines\n\n last\n line\n\n# Comment\n"
        #expect(
            try Fixture.events(example)[2]
                == "=VAL >\\nfolded line\\nnext line\\n  * bullet\\n\\n  * list\\n  * lines\\n\\nlast line\\n"
        )
    }

    @Test func `chomping indicator strips, clips or keeps the final line breaks`() throws {
        #expect(try Fixture.events("|-\n a\n\n")[2] == "=VAL |a")
        #expect(try Fixture.events("|\n a\n\n")[2] == "=VAL |a\\n")
        #expect(try Fixture.events("|+\n a\n\n")[2] == "=VAL |a\\n\\n")
        #expect(try Fixture.events(">-\n a\n b\n\n")[2] == "=VAL >a b")
        #expect(try Fixture.events(">\n a\n b\n\n")[2] == "=VAL >a b\\n")
        #expect(try Fixture.events(">+\n a\n b\n\n")[2] == "=VAL >a b\\n\\n")
    }

    @Test func `block scalar without content is empty unless its blank lines are kept`() throws {
        #expect(try Fixture.graph("a: |\nb: >\n\nc: |-\n") == #"{"a": "", "b": "", "c": ""}"#)
        #expect(try Fixture.graph("a: |+\n\n\nb: 1\n") == #"{"a": "\n\n", "b": 1}"#)
    }

    @Test func `indentation indicator counts from the parent's indentation`() throws {
        #expect(try Fixture.graph("a: |2\n    x\n   y\n") == #"{"a": "  x\n y\n"}"#)
        #expect(try Fixture.graph("- |1-\n  x\n- |-1\n  y\n") == #"[" x", " y"]"#)
        #expect(try Fixture.graph("a:\n  b: >1\n    x\n") == #"{"a": {"b": " x\n"}}"#)
    }

    @Test func `block scalar header takes a comment and the scalar ends at a shallower line`() throws {
        #expect(
            try Fixture.graph("a: | # note\n  x\n# not content\nb: >-   \n  y\n  z\nc: 1\n")
                == #"{"a": "x\n", "b": "y z", "c": 1}"#
        )
    }

    @Test func `block scalar is a root, a sequence entry and an anchored node`() throws {
        #expect(try Fixture.graph("|\nx\ny\n") == #""x\ny\n""#)
        #expect(try Fixture.graph("--- >-\n a\n b\n...\n") == #""a b""#)
        #expect(try Fixture.graph("- |\n  x\n- &t >-\n  y\n  z\n- *t\n") == #"["x\n", "y z", "y z"]"#)
    }

    @Test func `block scalar is always a string`() throws {
        #expect(try Fixture.graph("a: |-\n  42\nb: >-\n  true\nc: |-\n") == #"{"a": "42", "b": "true", "c": ""}"#)
    }
}

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `end of input is not a line break of a block scalar`() throws {
        #expect(try Fixture.events("a: |\n  x")[4] == "=VAL |x")
        #expect(try Fixture.events("a: |+\n  x")[4] == "=VAL |x")
        #expect(try Fixture.events("a: |\n  x\n   ")[4] == "=VAL |x\\n ")
        #expect(try Fixture.events("a: |")[4] == "=VAL |")
    }

    @Test func `block scalar header takes only its indicators and a comment`() {
        #expect(Fixture.refusal("a: |x\n") == "unexpectedCharacter(x) 1:5")
        #expect(Fixture.refusal("a: |0\n") == "unexpectedCharacter(0) 1:5")
        #expect(Fixture.refusal("a: |--\n") == "unexpectedCharacter(-) 1:6")
        #expect(Fixture.refusal("a: >#x\n") == "unexpectedCharacter(#) 1:5")
        #expect(Fixture.refusal("[|\n a\n]") == "unexpectedCharacter(|) 1:2")
    }

    @Test func `block scalar indentation is spaces and no blank line is deeper than it`() {
        #expect(Fixture.refusal("a: |\n\tx\n") == "tabIndentation 2:1")
        #expect(Fixture.refusal("a: |\n    \n  x\n") == "invalidIndentation 3:3")
        #expect(Fixture.refusal("a: |\n  x\n y\n") == "invalidIndentation 3:2")
    }

    @Test func `block scalar is not a key`() {
        #expect(Fixture.refusal("|\n a\n: b\n") == "trailingContent 3:1")
    }
}

extension `YAML.Parse Tests`.Test.Integration {
    @Test func `scalar limit bounds a block scalar by its content`() throws {
        let source = "a: |-\n  01234\n  56789\n\n"
        #expect(Fixture.failure(source, limits: YAML.Limits(scalarLength: 10)) == .scalarLimit)
        #expect(Fixture.failure(source, limits: YAML.Limits(scalarLength: 11)) == nil)
        #expect(Fixture.failure("|-\n  01234\n", limits: YAML.Limits(scalarLength: 4)) == .scalarLimit)
        #expect(Fixture.failure("|-\n  01234\n", limits: YAML.Limits(scalarLength: 5)) == nil)
        #expect(Fixture.failure("a: |+\n  0\n\n\n", limits: YAML.Limits(scalarLength: 3)) == .scalarLimit)
        #expect(Fixture.failure("a: |+\n  0\n\n\n", limits: YAML.Limits(scalarLength: 4)) == nil)
    }

    @Test func `workflow step with a run script composes`() throws {
        let source = """
            jobs:
              test:
                runs-on: ${{ matrix.os }}
                steps:
                  - uses: actions/checkout@v4
                  - name: Build & test
                    if: github.event_name == 'push'
                    run: |
                      swift build
                      swift test # every target

            """
        let expected =
            #"{"jobs": {"test": {"runs-on": "${{ matrix.os }}", "steps": [{"uses": "actions/checkout@v4"}, "#
            + #"{"name": "Build & test", "if": "github.event_name == 'push'", "#
            + #""run": "swift build\nswift test # every target\n"}]}}}"#
        #expect(try Fixture.graph(source) == expected)
    }
}
