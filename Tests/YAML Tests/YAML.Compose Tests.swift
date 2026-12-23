import Testing
import YAML

@Suite
struct `YAML.Compose Tests` {
    @Test func `each document of a stream is composed on its own`() throws {
        #expect(try Fixture.graphs("&a 1\n--- [&a 2, *a]\n") == ["1", "[2, 2]"])
        #expect(throws: Fixture.Error.compose(.undefinedAnchor(.init("a")))) {
            _ = try Fixture.graphs("&a 1\n--- *a\n")
        }
    }

    @Test func `one graph asks for exactly one document`() throws {
        #expect(throws: Fixture.Error.compose(.severalDocuments)) { _ = try Fixture.graph("a\n--- b\n") }
        #expect(throws: Fixture.Error.compose(.empty)) { _ = try Fixture.graph("") }
    }

    @Test func `alias means the latest node before it that has the anchor`() throws {
        #expect(try Fixture.graph("[&a 1, *a, &a 2, *a, *a]") == "[1, 1, 2, 2, 2]")
        #expect(try Fixture.graph("[&a 1, {k: *a, &a l: *a}]") == #"[1, {"k": 1, "l": "l"}]"#)
    }

    @Test func `limits hold for all documents of a stream together`() throws {
        let stream = try YAML.Parse.events("[a]\n--- [b]\n")
        #expect(try YAML.Compose.graphs(from: stream, limits: .init(nodes: 4)).count == 2)
        #expect(throws: YAML.Compose.Error.nodeLimit) {
            _ = try YAML.Compose.graphs(from: stream, limits: .init(nodes: 3))
        }
    }
}
