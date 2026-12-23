import Testing
import YAML

@Suite
struct `Suite Tests` {
    static let unterminated: Set = ["JEF9-02", "L24T-01"]

    @Test(arguments: Suite.cases.filter { !unterminated.contains($0.id) })
    func `reads a case of yaml-test-suite as its events state`(_ entry: Suite.Case) {
        #expect(Fixture.text(entry.source) == entry.events)
    }

    @Test
    func `line of spaces without a break at the end gives no break, by productions 70 and 165`() throws {
        let cases = Suite.cases.filter { Self.unterminated.contains($0.id) }
        #expect(
            try cases.map { try Fixture.contents(YAML.Parse.events($0.source)) } == [[""], ["foo", "x\n "]]
        )
    }
}
