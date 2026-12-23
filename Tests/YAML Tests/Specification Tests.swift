import Testing
import YAML

@Suite
struct `Specification Tests` {
    @Test func `examples 2 19 to 2 23 read types and tags`() throws {
        #expect(
            try Fixture.graph("canonical: 12345\ndecimal: +12345\noctal: 0o14\nhexadecimal: 0xC\n")
                == #"{"canonical": 12345, "decimal": 12345, "octal": 12, "hexadecimal": 12}"#
        )
        #expect(
            try Fixture.graph("canonical: 1.23015e+3\nexponential: 12.3015e+02\nfixed: 1230.15\nnegative infinity: -.inf\nnot a number: .nan\n")
                == #"{"canonical": 1230.15, "exponential": 1230.15, "fixed": 1230.15, "negative infinity": -inf, "not a number": nan}"#
        )
        #expect(
            try Fixture.graph("null:\nbooleans: [ true, false ]\nstring: '012345'\n")
                == #"{null: null, "booleans": [true, false], "string": "012345"}"#
        )
        #expect(
            try Fixture.graph("canonical: 2001-12-15T02:59:43.1Z\niso8601: 2001-12-14t21:59:43.10-05:00\nspaced: 2001-12-14 21:59:43.10 -5\ndate: 2002-12-14\n")
                == #"{"canonical": "2001-12-15T02:59:43.1Z", "iso8601": "2001-12-14t21:59:43.10-05:00", "spaced": "2001-12-14 21:59:43.10 -5", "date": "2002-12-14"}"#
        )
        let events = try Fixture.events(
            "---\nnot-date: !!str 2002-04-28\n\npicture: !!binary |\n R0lGODlhDAAMAIQAAP//9/X\n 56enmleECcgggoBADs=\n\napplication specific tag: !something |\n The semantics of the tag\n above may be different for\n different documents.\n"
        )
        #expect(events[4] == "=VAL <tag:yaml.org,2002:str> :2002-04-28")
        #expect(events[6] == #"=VAL <tag:yaml.org,2002:binary> |R0lGODlhDAAMAIQAAP//9/X\n56enmleECcgggoBADs=\n"#)
        #expect(
            events[8]
                == #"=VAL <!something> |The semantics of the tag\nabove may be different for\ndifferent documents.\n"#
        )
    }

    @Test func `examples of chapter 5 on characters`() throws {
        #expect(try Fixture.events("\u{FEFF}# Comment only.\n") == ["+STR", "-STR"])
        #expect(Fixture.refusal("- Invalid use of BOM\n\u{FEFF}\n- Inside a document.\n") == "trailingContent 3:1")
        #expect(Fixture.refusal("commercial-at: @text\n") == "unexpectedCharacter(@) 1:16")
        #expect(Fixture.refusal("grave-accent: `text\n") == "unexpectedCharacter(`) 1:15")
        #expect(
            try Fixture.graph("|\n  Line break (no glyph)\n  Line break (glyphed)\n")
                == #""Line break (no glyph)\nLine break (glyphed)\n""#
        )
        let escapes = #"""
            - "Fun with \\"
            - "\" \a \b \e \f"
            - "\n \r \t \v \0"
            - "\  \_ \N \L \P \
              \x41 \u0041 \U00000041"
            """#
        #expect(
            try Fixture.contents(YAML.Parse.events(escapes)) == [
                "Fun with \\", "\" \u{07} \u{08} \u{1B} \u{0C}", "\n \r \t \u{0B} \0",
                "  \u{A0} \u{85} \u{2028} \u{2029} A A A",
            ]
        )
        #expect(Fixture.refusal("Bad escapes:\n  \"\\c\n  \\xq-\"\n") == "unexpectedCharacter(c) 2:5")
        #expect(Fixture.refusal("Bad escapes:\n  \"\\xq-\"\n") == "unexpectedCharacter(q) 2:6")
    }

    @Test func `examples of chapter 6 on directives, tags and lines`() throws {
        #expect(Fixture.refusal("%YAML 1.2\n%YAML 1.1\nfoo\n") == "duplicateDirective 2:1")
        #expect(Fixture.refusal("%TAG ! !foo\n%TAG ! !foo\nbar\n") == "duplicateDirective 2:1")
        #expect(Fixture.refusal("- !<!> foo\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("- !<$:?> bar\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("%TAG !e! tag:example,2000:app/\n---\n- !e! foo\n") == "unexpectedCharacter( ) 3:6")
        #expect(Fixture.refusal("%TAG !e! tag:example,2000:app/\n---\n- !h!bar baz\n") == "undefinedHandle(!h!) 3:3")
    }

    @Test func `examples of chapters 7 to 9 on keys, block scalars and documents`() throws {
        #expect(
            try Fixture.graph("{\nunquoted : \"separate\",\nhttps://foo.com,\nomitted value:,\n: omitted key,\n}\n")
                == #"{"unquoted": "separate", "https://foo.com": null, "omitted value": null, null: "omitted key"}"#
        )
        #expect(
            try Fixture.graph("- [ YAML : separate ]\n- [ : empty key entry ]\n- [ {JSON: like}:adjacent ]\n")
                == #"[[{"YAML": "separate"}], [{null: "empty key entry"}], [{{"JSON": "like"}: "adjacent"}]]"#
        )
        #expect(Fixture.refusal("[ foo\n bar: invalid ]") == "unexpectedCharacter(:) 2:5")
        #expect(Fixture.refusal("[ \"foo" + String(repeating: ".", count: 1024) + "bar\": invalid ]") == "keyLimit 1:3")
        #expect(Fixture.refusal("- |\n  \n \n text\n") == "invalidIndentation 4:2")
        #expect(Fixture.refusal("- >\n  text\n text\n") == "invalidIndentation 3:2")
        #expect(Fixture.refusal("- |2\n text\n") == "invalidIndentation 2:2")
        #expect(
            try Fixture.graph(">\n\n folded\n line\n\n next\n line\n   * bullet\n\n   * list\n   * lines\n\n last\n line\n\n# Comment\n")
                == #""\nfolded line\nnext line\n  * bullet\n\n  * list\n  * lines\n\nlast line\n""#
        )
        #expect(try Fixture.graph("\u{FEFF}# Comment\n# lines\nDocument\n") == #""Document""#)
    }

    @Test func `examples of chapter 10 resolve the types of each schema`() throws {
        #expect(
            try Fixture.graph("Block style: !!map\n  Clark : Evans\n  Oren  : Ben-Kiki\n\nFlow style: !!map { Clark: Evans, Oren: Ben-Kiki }\n")
                == #"{"Block style": {"Clark": "Evans", "Oren": "Ben-Kiki"}, "Flow style": {"Clark": "Evans", "Oren": "Ben-Kiki"}}"#
        )
        #expect(
            try Fixture.graph("Block style: !!seq\n- Clark Evans\n- Oren Ben-Kiki\n\nFlow style: !!seq [ Clark Evans, Oren Ben-Kiki ]\n")
                == #"{"Block style": ["Clark Evans", "Oren Ben-Kiki"], "Flow style": ["Clark Evans", "Oren Ben-Kiki"]}"#
        )
        #expect(
            try Fixture.graph("Block style: !!str |-\n  String: just a theory.\n\nFlow style: !!str \"String: just a theory.\"\n")
                == #"{"Block style": "String: just a theory.", "Flow style": "String: just a theory."}"#
        )
        #expect(
            try Fixture.graph("!!null null: value for null key\nkey with null value: !!null null\n")
                == #"{null: "value for null key", "key with null value": null}"#
        )
        #expect(
            try Fixture.graph("YAML is a superset of JSON: !!bool true\nPluto is a planet: !!bool false\n")
                == #"{"YAML is a superset of JSON": true, "Pluto is a planet": false}"#
        )
        #expect(
            try Fixture.graph("negative: !!int -12\nzero: !!int 0\npositive: !!int 34\n")
                == #"{"negative": -12, "zero": 0, "positive": 34}"#
        )
        #expect(
            try Fixture.graph("negative: !!float -1\nzero: !!float 0\npositive: !!float 2.3e4\ninfinity: !!float .inf\nnot a number: !!float .nan\n")
                == #"{"negative": -1.0, "zero": 0.0, "positive": 23000.0, "infinity": inf, "not a number": nan}"#
        )
        #expect(
            try Fixture.graph(
                "A null: null\nBooleans: [ true, false ]\nIntegers: [ 0, -0, 3, -19 ]\nFloats: [ 0., -0.0, 12e03, -2E+05 ]\nInvalid: [ True, Null,\n  0o7, 0x3A, +12.3 ]\n",
                schema: .json
            )
                == #"{"A null": null, "Booleans": [true, false], "Integers": [0, 0, 3, -19], "Floats": [0.0, -0.0, 12000.0, -200000.0], "Invalid": ["True", "Null", "0o7", "0x3A", "+12.3"]}"#
        )
        #expect(
            try Fixture.graph(
                "A null: null\nAlso a null: # Empty\nNot a null: \"\"\nBooleans: [ true, True, false, FALSE ]\nIntegers: [ 0, 0o7, 0x3A, -19 ]\nFloats: [\n  0., -0.0, .5, +12e03, -2E+05 ]\nAlso floats: [\n  .inf, -.Inf, +.INF, .NAN ]\n"
            )
                == #"{"A null": null, "Also a null": null, "Not a null": "", "Booleans": [true, true, false, false], "Integers": [0, 7, 58, -19], "Floats": [0.0, -0.0, 0.5, 12000.0, -200000.0], "Also floats": [inf, -inf, inf, nan]}"#
        )
    }
}
