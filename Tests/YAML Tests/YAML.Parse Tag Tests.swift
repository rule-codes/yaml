import Testing
import YAML

extension `YAML.Parse Tests`.Test.Unit {
    static func tags(_ source: String) throws -> [YAML.Tag] {
        try YAML.Parse.events(source).events.compactMap { event in
            switch event {
            case .scalar(_, _, let tag, _, _), .sequenceStart(_, let tag, _, _),
                .mappingStart(_, let tag, _, _):
                tag

            default: nil
            }
        }
    }

    @Test func `shorthand tag is resolved through the handles of its document`() throws {
        #expect(
            try Self.tags("!!seq [!!str a, !!int 1, !!float 1, !!bool true, !!null '', !!map {}]") == [
                .sequence, .string, .integer, .floating, .boolean, .null, .mapping,
            ]
        )
        #expect(try Self.tags("[!a b, !!set {}]").dropFirst() == [.local("!a"), .global("tag:yaml.org,2002:set")])
        #expect(try Self.tags("%TAG !e! tag:e.org,2000:\n--- !e!a%21%C3%A9 b\n") == [.global("tag:e.org,2000:a!é")])
        #expect(try Self.tags("%TAG ! tag:e.org:\n--- !a b\n") == [.global("tag:e.org:a")])
        #expect(try Self.tags("%TAG !! !my-\n--- !!a b\n") == [.local("!my-a")])
    }

    @Test func `verbatim tag is taken as it stands`() throws {
        #expect(try Self.tags("!<tag:yaml.org,2002:str> 1") == [.string])
        #expect(try Self.tags("%TAG ! x:\n--- !<!a> 1") == [.local("!a")])
        #expect(try Self.tags("!<x:%41> 1") == [.global("x:%41")])
    }

    @Test func `verbatim tag takes every character of a scheme`() throws {
        #expect(try Self.tags("!<a+b.c-1:d> 1") == [.global("a+b.c-1:d")])
        #expect(Fixture.refusal("!<a_b:d> 1") == "invalidTag 1:1")
        #expect(Fixture.refusal("!<1:d> 1") == "invalidTag 1:1")
    }

    @Test func `escaped octets of a tag are read in both cases`() throws {
        #expect(try Self.tags("!a%2f%2F%7e b") == [.local("!a//~")])
        #expect(Fixture.refusal("!a%G0 b") == "invalidTag 1:1")
        #expect(Fixture.refusal("!a%0G b") == "invalidTag 1:1")
    }

    @Test func `properties on their own line belong to the flow collection below them`() throws {
        #expect(try Fixture.events("&a\n[b]\n")[2] == "+SEQ [] &a")
        #expect(try Fixture.events("&a\n!!map {b: c}\n")[2] == "+MAP {} &a <tag:yaml.org,2002:map>")
        #expect(try Fixture.events("&a\n!b 'c'\n")[2] == "=VAL &a <!b> 'c")
    }

    @Test func `non-specific tag gives a node the tag of its kind`() throws {
        #expect(try Self.tags("[! 1, ! [], ! {}, 1, '1']").dropFirst() == [.string, .sequence, .mapping, .nonSpecific, .string])
        #expect(try Fixture.graph("[! 1, 1]") == #"["1", 1]"#)
    }

    @Test func `properties stand in either order and before a key or a collection`() throws {
        #expect(
            try Fixture.events("&m !!map\n&k !!str a: !!int &v 1\n") == [
                "+STR", "+DOC", "+MAP &m <tag:yaml.org,2002:map>", "=VAL &k <tag:yaml.org,2002:str> :a",
                "=VAL &v <tag:yaml.org,2002:int> :1", "-MAP", "-DOC", "-STR",
            ]
        )
        #expect(try Fixture.events("- &a\n- !!str\n")[3...4] == ["=VAL &a :", "=VAL <tag:yaml.org,2002:str> :"])
        #expect(try Fixture.events("a: &s\n- b\n")[4] == "+SEQ &s")
        #expect(try Fixture.graph("[&a , !!str , &b : c]") == #"[null, "", {null: "c"}]"#)
    }

    @Test(
        arguments: [
            ("[!]", "=VAL <tag:yaml.org,2002:str> :"), ("[!!str]", "=VAL <tag:yaml.org,2002:str> :"),
            ("[!!str, a]", "=VAL <tag:yaml.org,2002:str> :"), ("{a: !}", "=VAL <tag:yaml.org,2002:str> :"),
            ("{!}", "=VAL <tag:yaml.org,2002:str> :"), ("[&a]", "=VAL &a :"), ("{a: &a}", "=VAL &a :"),
            ("[!\n[]]", "+SEQ [] <tag:yaml.org,2002:seq>"), ("[&a\t{}]", "+MAP {} &a"),
        ]
    )
    func `property of an empty node or apart from its content is read by production 161`(
        source: String,
        event: String
    ) throws {
        #expect(try Fixture.events(source).contains(event))
    }

    @Test(arguments: [("[&a\"b\"]", "=VAL &a\"b\" :"), ("{&a\"b\" : c}", "=VAL &a\"b\" :"), ("{a: &a\"b\"}", "=VAL &a\"b\" :"), ("[!!str'a']", "=VAL <tag:yaml.org,2002:str'a'> :")])
    func `quote is a character of a name or a tag by productions 40 and 103`(source: String, event: String) throws {
        #expect(try Fixture.events(source).contains(event))
    }

    @Test func `stated type has the content the schema gives it`() throws {
        let stream = try YAML.Parse.events("[!!float 1, !!int 0x1F, !!null '', !!bool 'yes']")
        let graph = try YAML.Compose.graph(from: stream)
        guard case .sequence(let children)? = graph[graph.root]?.kind else {
            Issue.record("Expected a sequence")
            return
        }
        #expect(children.map { graph[$0]?.kind } == [.scalar("1.0"), .scalar("31"), .scalar("null"), .scalar("yes")])
        #expect(children.map { graph[$0]?.tag } == [.floating, .integer, .null, .boolean])
    }
}

extension `YAML.Parse Tests`.Test.`Edge Case` {
    @Test func `tag that is wrong throws with its position`() {
        #expect(Fixture.refusal("- !e!a b\n") == "undefinedHandle(!e!) 1:3")
        #expect(Fixture.refusal("- !<!> b\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("- !<a> b\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("- !<a b\n") == "unexpectedCharacter( ) 1:6")
        #expect(Fixture.refusal("- !!a%4 b\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("- !!a%FF b\n") == "invalidTag 1:3")
        #expect(Fixture.refusal("- !! b\n") == "unexpectedCharacter( ) 1:5")
        #expect(Fixture.refusal("- !a[] b\n") == "unexpectedCharacter([) 1:5")
        #expect(Fixture.refusal("- !a, b\n") == "unexpectedCharacter(,) 1:5")
    }

    @Test(
        arguments: ["![]", "![a]", "!{}", "!!seq[]", "!!map{}", "!a[]", "!<x:a>[]", "&a[]", "&a{}", "!a &b[]", "&b !{}"]
    )
    func `property directly before a collection throws by productions 96 and 161`(node: String) {
        for source in ["[\(node)]", "{\(node): b}", "{a: \(node)}", "{? \(node)}", "[\(node): b]", "[a, \(node)]", "- \(node)", node] {
            #expect(Fixture.refusal(source)?.hasPrefix("unexpectedCharacter(") == true, "\(source)")
        }
        #expect(Fixture.refusal("[\(node)]")?.hasSuffix(" 1:\(node.prefix { $0 != "[" && $0 != "{" }.count + 2)") == true)
    }

    @Test(arguments: ["!\"a\"", "!!str\"a\"", "!a\"b\""])
    func `tag directly before a quoted scalar throws by productions 40 and 161`(node: String) {
        for source in ["[\(node)]", "{\(node): b}", "{a: \(node)}", node] {
            #expect(Fixture.refusal(source)?.hasPrefix("unexpectedCharacter(\") ") == true, "\(source)")
        }
    }

    @Test func `node takes one anchor and one tag, and an alias none`() {
        #expect(Fixture.refusal("&a &b c\n") == "unexpectedCharacter(&) 1:4")
        #expect(Fixture.refusal("!a !b c\n") == "unexpectedCharacter(!) 1:4")
        #expect(Fixture.refusal("&a\n&b c\n") == "unexpectedCharacter(&) 2:1")
        #expect(Fixture.refusal("&a\n&b\n c\n") == "unexpectedCharacter(&) 2:1")
        #expect(Fixture.refusal("&a\n&b |\n c\n") == "unexpectedCharacter(&) 2:1")
        #expect(Fixture.refusal("- &a b\n- &c *a\n") == "unexpectedCharacter(*) 2:6")
        #expect(Fixture.refusal("- &a b\n- &c\n  *a\n") == "unexpectedCharacter(*) 3:3")
    }
}
