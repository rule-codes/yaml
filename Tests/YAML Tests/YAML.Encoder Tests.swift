import Testing
import YAML
import YAML_Standard_Library_Integration

@Suite
struct `YAML.Encoder Tests` {
    private func failure(_ value: some Encodable, limits: YAML.Limits = .default) -> String? {
        do throws(EncodingError) {
            _ = try YAML.encode(value, limits: limits)
            return nil
        } catch {
            guard case .invalidValue(_, let context) = error else { return "unknown" }
            return context.debugDescription
        }
    }

    struct Pair: Encodable {
        enum Key: CodingKey { case a, b }

        func encode(to encoder: any Encoder) throws {
            var first = encoder.container(keyedBy: Key.self)
            try first.encode(1, forKey: .a)
            try first.encode(2, forKey: .a)
            var second = encoder.container(keyedBy: Key.self)
            try second.encode(3, forKey: .b)
        }
    }

    struct Row: Encodable {
        func encode(to encoder: any Encoder) throws {
            var first = encoder.unkeyedContainer()
            try first.encode(1)
            var second = encoder.unkeyedContainer()
            try second.encode(2)
        }
    }

    struct Silent: Encodable {
        func encode(to encoder: any Encoder) {}
    }

    @Test func `container asked twice is the same one, and the last value of a key stays`() throws {
        #expect(try YAML.encode(Pair()) == "a: 2\nb: 3\n")
        #expect(try YAML.encode(Row()) == "- 1\n- 2\n")
    }

    @Test func `value that writes nothing is an empty mapping`() throws {
        #expect(try YAML.encode(Silent()) == "{}\n")
    }

    @Test func `key of a dictionary keeps its type`() throws {
        #expect(try YAML.encode(["1": "a"]) == "'1': a\n")
        #expect(try YAML.encode([1: "a"]) == "1: a\n")
        #expect(try YAML.encode([true: "a"]) == "true: a\n")
    }

    @Test func `numbers that are not finite have their own spelling`() throws {
        #expect(try YAML.encode([Double.nan, .infinity, -.infinity]) == "- .nan\n- .inf\n- -.inf\n")
    }

    @Test func `value that no text gives is refused`() {
        #expect(failure([[1]], limits: .init(depth: 2)) == nil)
        #expect(failure([[1]], limits: .init(depth: 1)) == "The value is nested deeper than 1 levels.")
        #expect(failure(Row(), limits: .init(depth: 0)) == "The value could not be written: depthLimit.")
        #expect(failure([Double.nan: 1, -.nan: 2]) == "The value is not a YAML graph.")
    }

    struct Refusing: Encodable {
        struct Refusal: Swift.Error {}

        func encode(to encoder: any Encoder) throws { throw Refusal() }
    }

    @Test func `error of another type is kept beneath one that has the path`() throws {
        let error = #expect(throws: EncodingError.self) { try YAML.encode([Refusing()]) }
        guard case .invalidValue(_, let context) = error else {
            Issue.record("Expected an invalid value")
            return
        }
        #expect(context.codingPath.map(\.stringValue) == ["Index 0"])
        #expect(context.underlyingError is Refusing.Refusal)
        #expect(
            context.debugDescription
                == "Refusing threw an error that was not an EncodingError; it is preserved as the underlying error."
        )
    }

    @Test func `many documents are written in one pass over their events`() throws {
        let count = 100_000
        let text = try YAML.encode(documents: Array(repeating: 1, count: count))
        #expect(text.split(separator: "\n").filter { $0 == "--- 1" }.count == count - 1)
    }
}
