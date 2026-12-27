import Testing
import YAML

@Suite
struct `YAML.Present.Error Tests` {
    @Test func `stream that is not well formed is refused at its event`() {
        let mark = Fixture.mark
        #expect(Fixture.refusal(.init(events: [])) == .unexpectedEnd)
        #expect(Fixture.refusal(.init(events: [.streamEnd(mark)])) == .unexpectedEvent(index: 0))
        #expect(
            Fixture.refusal(.init(events: [.streamStart(mark), .streamEnd(mark), .streamEnd(mark)]))
                == .unexpectedEvent(index: 2)
        )
        #expect(Fixture.refusal(Fixture.document([])) == .unexpectedEvent(index: 2))
        #expect(
            Fixture.refusal(.init(events: [.streamStart(mark), Fixture.scalar("a"), .streamEnd(mark)]))
                == .unexpectedEvent(index: 1)
        )
        #expect(
            Fixture.refusal(Fixture.document([Fixture.scalar("a"), Fixture.scalar("b")]))
                == .unexpectedEvent(index: 3)
        )
        #expect(
            Fixture.refusal(Fixture.document(Fixture.mapping([Fixture.scalar("a")])))
                == .unexpectedEvent(index: 4)
        )
        #expect(
            Fixture.refusal(Fixture.document([.sequenceStart(anchor: nil, tag: .nonSpecific, style: .block, mark: mark), .mappingEnd(mark)]))
                == .unexpectedEvent(index: 3)
        )
        #expect(
            Fixture.refusal(.init(events: Array(Fixture.document(Fixture.sequence([])).events.prefix(3))))
                == .unexpectedEnd
        )
    }

    @Test func `names that YAML cannot write are refused`() {
        for name in ["", "a b", "a]", "\u{1}"] {
            #expect(
                Fixture.refusal(Fixture.document([Fixture.scalar("a", anchor: name)]))
                    == .invalidAnchor(.init(name))
            )
        }
        for tag in [YAML.Tag.local("!"), .global("a"), .global("urn:\u{E9}")] {
            #expect(Fixture.refusal(Fixture.document([Fixture.scalar("a", tag: tag)])) == .invalidTag(tag))
        }
        #expect(
            Fixture.refusal(Fixture.document([.alias(.init("a"), Fixture.mark)]))
                == .undefinedAnchor(.init("a"))
        )
    }

    @Test func `anchor holds only for its own document`() {
        let documents =
            Fixture.document([Fixture.scalar("a", anchor: "x")]).events.dropLast()
            + Fixture.document([.alias(.init("x"), Fixture.mark)]).events.dropFirst()
        #expect(Fixture.refusal(.init(events: Array(documents))) == .undefinedAnchor(.init("x")))
    }

    @Test func `directives that YAML cannot write are refused`() {
        for directive in [
            YAML.Presentation.Directive.tag(handle: "e", prefix: "a"),
            .tag(handle: "!e!", prefix: ""),
            .reserved(name: "TAG", parameters: []),
            .reserved(name: "A", parameters: ["#b"]),
        ] {
            #expect(
                Fixture.refusal(Fixture.document([Fixture.scalar("a")], directives: [directive]))
                    == .invalidDirective(directive)
            )
        }
        #expect(
            Fixture.refusal(
                Fixture.document(
                    [Fixture.scalar("a")],
                    directives: [.version(.version12), .version(.version12)]
                )
            ) == .invalidDirective(.version(.version12))
        )
    }

    @Test func `node that no text gives is refused`() {
        #expect(
            Fixture.refusal(Fixture.document(Fixture.sequence([Fixture.scalar("")], .flow)))
                == .emptyNode(index: 3)
        )
        #expect(
            Fixture.refusal(Fixture.document([Fixture.scalar("a", .block)]))
                == .invalidStyle(.block, index: 2)
        )
        #expect(
            Fixture.refusal(Fixture.document(Fixture.sequence([], .plain)))
                == .invalidStyle(.plain, index: 2)
        )
    }

    @Test func `depth and indentation have bounds`() {
        let deep = Fixture.document(Fixture.sequence(Fixture.sequence([Fixture.scalar("a")])))
        #expect(Fixture.refusal(deep, limits: .init(depth: 2)) == nil)
        #expect(Fixture.refusal(deep, limits: .init(depth: 1)) == .depthLimit)
        for style in [YAML.Presentation.Style.block, .flow] {
            let pair = Fixture.document(Fixture.mapping([Fixture.scalar("a"), Fixture.scalar("b")], style))
            #expect(Fixture.refusal(pair, limits: .init(depth: 1)) == nil)
            #expect(Fixture.refusal(pair, limits: .init(depth: 0)) == .depthLimit)
            let list = Fixture.document(Fixture.sequence([Fixture.scalar("a")], style))
            #expect(Fixture.refusal(list, limits: .init(depth: 1)) == nil)
            #expect(Fixture.refusal(list, limits: .init(depth: 0)) == .depthLimit)
            #expect(Fixture.refusal(Fixture.document(Fixture.sequence([], style)), limits: .init(depth: 0)) == nil)
        }
        for indentation in [UInt(1), 9] {
            #expect(Fixture.refusal(deep, options: .init(indentation: indentation)) == nil)
        }
        for indentation in [UInt(0), 10] {
            #expect(
                Fixture.refusal(deep, options: .init(indentation: indentation))
                    == .invalidIndentation(indentation)
            )
        }
    }
}
