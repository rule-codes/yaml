import Testing
import YAML
import YAML_Standard_Library_Integration

@Suite
struct `YAML.Decoder Tests` {
    struct Point: Codable, Equatable {
        let x: Int
        let y: Int
    }

    private func failure<T: Decodable>(
        _ type: T.Type,
        _ text: String,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default
    ) -> String? {
        do throws(DecodingError) {
            _ = try YAML.decode(type, from: text, schema: schema, limits: limits)
            return nil
        } catch {
            return switch error {
            case .typeMismatch(_, let context): "mismatch: " + context.debugDescription

            case .valueNotFound(_, let context): "value: " + context.debugDescription

            case .keyNotFound(_, let context): "key: " + context.debugDescription

            case .dataCorrupted(let context): "corrupt: " + context.debugDescription

            @unknown default: "unknown"
            }
        }
    }

    @Test(
        arguments: [
            ("[]", "mismatch: Expected to decode Int but found a sequence instead. (line 1, column 1)"),
            ("{}", "mismatch: Expected to decode Int but found a mapping instead. (line 1, column 1)"),
            ("null", "value: Expected to decode Int but found null instead. (line 1, column 1)"),
            ("true", "mismatch: Expected to decode Int but found a boolean instead. (line 1, column 1)"),
            ("a", "mismatch: Expected to decode Int but found text instead. (line 1, column 1)"),
            ("!!int a", "corrupt: a is tagged as an integer and is not one. (line 1, column 7)"),
            ("!!int '-'", "corrupt: - is tagged as an integer and is not one. (line 1, column 7)"),
            ("!!int 0x", "corrupt: 0x is tagged as an integer and is not one. (line 1, column 7)"),
            ("!!int 1.5", "corrupt: 1.5 is tagged as an integer and is not one. (line 1, column 7)"),
            ("1.5", "corrupt: The number 1.5 is not a Int without cutting its fraction. (line 1, column 1)"),
            ("1e300", "corrupt: The number 1e300 does not fit in Int. (line 1, column 1)"),
            (".inf", "corrupt: The number .inf is not a Int without cutting its fraction. (line 1, column 1)"),
            ("9007199254740994.0", "corrupt: The number 9007199254740994.0 does not fit in Int. (line 1, column 1)"),
        ]
    )
    func `integer that is not there is refused with what is`(_ text: String, _ expected: String) {
        #expect(failure(Int.self, text) == expected)
    }

    @Test func `other scalars that are not there are refused with what is`() {
        #expect(failure(Bool.self, "1") == "mismatch: Expected to decode Bool but found a number instead. (line 1, column 1)")
        #expect(failure(Bool.self, "!!bool yes") == "corrupt: yes is tagged as a boolean and is not one. (line 1, column 8)")
        #expect(failure(String.self, "[a]") == "mismatch: Expected to decode String but found a sequence instead. (line 1, column 1)")
        #expect(failure(String.self, "~") == "value: Expected to decode String but found null instead. (line 1, column 1)")
        #expect(failure(Double.self, "{}") == "mismatch: Expected to decode Double but found a mapping instead. (line 1, column 1)")
        #expect(failure(Double.self, "a") == "mismatch: Expected to decode Double but found text instead. (line 1, column 1)")
        #expect(failure(Double.self, "!!float a") == "corrupt: a is tagged as a number and is not one. (line 1, column 9)")
        #expect(failure(Float.self, "1e300") == "corrupt: The number 1e300 does not fit in Float. (line 1, column 1)")
    }

    @Test func `number is read from every spelling that keeps its value`() throws {
        #expect(try YAML.decode([Int].self, from: "[1e3, 2.0, 9007199254740992.0]") == [1000, 2, 9_007_199_254_740_992])
        #expect(try YAML.decode([Double].self, from: "[0o17, 0x1F, 1e3]") == [15, 31, 1000])
        #expect(try YAML.decode([Double].self, from: "[!!float .inf, !!float -.Inf]") == [.infinity, -.infinity])
        #expect(try YAML.decode([Double].self, from: "[.inf, -.inf]", schema: .failsafe) == [.infinity, -.infinity])
        #expect(try YAML.decode([Bool].self, from: "[true, !own False]", schema: .failsafe) == [true, false])
    }

    @Test func `container that is not there is refused with what is`() {
        #expect(failure([Int].self, "a: 1")?.hasSuffix("but found a mapping instead. (line 1, column 1)") == true)
        #expect(failure(Point.self, "[1]")?.hasSuffix("but found a sequence instead. (line 1, column 1)") == true)
        #expect(failure(Point.self, "x: 1") == "key: No value associated with key y. (line 1, column 1)")
        #expect(
            failure(Point.self, "[a]: 1") == "corrupt: A key of the mapping is a collection, which no coding key names. (line 1, column 1)"
        )
        #expect(failure(Point.self, "1: 1\n'1': 2") == "corrupt: Two keys of the mapping are written 1. (line 1, column 1)")
        #expect(failure([Int: Int].self, "1: 1\n1.0: 2") == "corrupt: Two keys of the mapping are read as 1. (line 2, column 6)")
    }

    struct Short: Decodable {
        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            _ = try container.decode(Int.self)
            _ = try container.decode(Int.self)
        }
    }

    struct Child: Decodable {
        enum Key: CodingKey { case a }

        init(from decoder: any Decoder) throws {
            _ = try decoder.container(keyedBy: Key.self).superDecoder()
        }
    }

    @Test func `sequence that ends and parent that is missing are refused`() {
        #expect(failure(Short.self, "[1]") == "value: Unkeyed container is at end: 1 element(s) available. (line 1, column 1)")
        #expect(failure(Child.self, "a: 1") == "key: No value associated with key super. (line 1, column 1)")
    }

    struct Refusing: Decodable {
        struct Refusal: Swift.Error {}

        init(from decoder: any Decoder) throws { throw Refusal() }
    }

    @Test func `error of another type is kept beneath one that has the path`() throws {
        let error = #expect(throws: DecodingError.self) { try YAML.decode([Refusing].self, from: "[a]") }
        guard case .dataCorrupted(let context) = error else {
            Issue.record("Expected corrupt data")
            return
        }
        #expect(context.codingPath.map(\.stringValue) == ["Index 0"])
        #expect(context.underlyingError is Refusing.Refusal)
        #expect(
            context.debugDescription
                == "Refusing threw an error that was not a DecodingError; it is preserved as the underlying error."
        )
    }

    enum Color: String, Codable, CodingKeyRepresentable { case red, blue }

    @Test func `key that represents a coding key is read and written as the standard library does`() throws {
        let value = [Color.red: 1]
        let text = try YAML.encode(value)
        #expect(text == "red: 1\n")
        #expect(try YAML.decode([Color: Int].self, from: text) == value)
    }

    struct Names: Decodable {
        struct Key: CodingKey {
            let stringValue: String
            let intValue: Int?

            init(stringValue: String) { (self.stringValue, intValue) = (stringValue, nil) }

            init?(intValue: Int) { nil }
        }

        let names: [String]

        init(from decoder: any Decoder) throws {
            names = try decoder.container(keyedBy: Key.self).allKeys.map(\.stringValue)
        }
    }

    @Test func `key is named by its text and by its content when that is quoted`() throws {
        #expect(try YAML.decode(Names.self, from: "0x1A: a\n'b''c': d\nTrue: e\n").names == ["0x1A", "b'c", "True"])
        #expect(failure([String: Int].self, "[a]: 1") == "mismatch: Expected to decode String but found a sequence instead. (line 1, column 1)")
        #expect(failure([Color: Int].self, "green: 1")?.hasPrefix("corrupt: ") == true)
    }

    struct Tower: Decodable {
        let above: [Tower]

        init(from decoder: any Decoder) throws { above = try decoder.singleValueContainer().decode([Tower].self) }
    }

    @Test func `limits hold for what is decoded`() {
        #expect(failure(String.self, "ab", limits: .init(inputBytes: 1)) == "corrupt: The text is not YAML: inputLimit.")
        #expect(failure([[Int]].self, "[[1]]", limits: .init(depth: 1)) == "corrupt: The text is not YAML: depthLimit.")
        #expect(failure(Tower.self, "&a [*a]", limits: .init(depth: 2)) == "corrupt: The value is nested deeper than 2 levels. (line 1, column 4)")
        let shared = "- &a [1]\n- *a\n"
        #expect(failure([[Int]].self, shared, limits: .init(nodes: 4)) == nil)
        #expect(failure([[Int]].self, shared, limits: .init(nodes: 3)) == "corrupt: The text stands for more than 3 nodes. (line 1, column 7)")
        let points = "- &a {x: 1, y: 2}\n- *a\n- *a\n"
        #expect(failure([Point].self, points, limits: .init(nodes: 15)) == nil)
        #expect(failure([Point].self, points, limits: .init(nodes: 14))?.contains("more than 14 nodes") == true)
        #expect(failure([[Int]].self, "[[1]]", limits: .init(depth: 2)) == nil)
    }

    @Test func `text that does not compose is refused at its place`() {
        #expect(failure([Int].self, "[*a]")?.hasSuffix(" (line 1, column 2)") == true)
        #expect(failure([String: Int].self, "a: 1\na: 2")?.hasSuffix(" (line 2, column 1)") == true)
        #expect(failure([Int].self, "[1, 2]", limits: .init(nodes: 2))?.hasSuffix(" (line 1, column 5)") == true)
        #expect(failure(Int.self, "1\n--- 2\n") == "corrupt: Expected one document but the text holds 2.")
    }
}
