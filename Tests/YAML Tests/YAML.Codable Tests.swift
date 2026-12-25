import Byte
import Testing
import YAML
import YAML_Standard_Library_Integration

@Suite
struct `Codable Tests` {
    struct Point: Codable, Equatable, Hashable {
        let x: Int
        let y: Int
    }

    struct Span: Codable, Equatable {
        let low: Int
        let high: Int

        init(low: Int, high: Int) {
            self.low = low
            self.high = high
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            let parts = try container.decode(String.self).split(separator: ".").compactMap { Int($0) }
            guard parts.count == 2 else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "not a span")
            }
            self.init(low: parts[0], high: parts[1])
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode("\(low)..\(high)")
        }
    }

    class Base: Codable {
        let name: String
        init(name: String) { self.name = name }
    }

    final class Derived: Base {
        let size: Int
        let list: [[Int]]

        enum CodingKeys: String, CodingKey { case size, list }

        init(name: String, size: Int, list: [[Int]]) {
            self.size = size
            self.list = list
            super.init(name: name)
        }

        required init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            size = try container.decode(Int.self, forKey: .size)
            var outer = try container.nestedUnkeyedContainer(forKey: .list)
            var rows: [[Int]] = []
            while !outer.isAtEnd { rows.append(try outer.decode([Int].self)) }
            list = rows
            try super.init(from: container.superDecoder())
        }

        override func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(size, forKey: .size)
            var outer = container.nestedUnkeyedContainer(forKey: .list)
            for row in list { try outer.encode(row) }
            try super.encode(to: container.superEncoder())
        }
    }

    @Test func `keyed, unkeyed, single value, nested containers and super`() throws {
        let value = Derived(name: "a", size: 2, list: [[1, 2], []])
        let text = try YAML.encode(value)
        let read = try YAML.decode(Derived.self, from: text)
        #expect(read.name == "a")
        #expect(read.size == 2)
        #expect(read.list == [[1, 2], []])
    }

    @Test func `the schema and the asked type resolve a scalar`() throws {
        struct Loose: Codable, Equatable {
            let version: String
            let price: String
            let flag: String
            let ratio: Double
        }
        let text = "version: 1.10\nprice: 450.00\nflag: True\nratio: 2\n"
        #expect(try YAML.decode(Loose.self, from: text) == .init(version: "1.10", price: "450.00", flag: "True", ratio: 2))
        #expect(try YAML.decode([Int].self, from: "[012, 0x1A, 0o17, +5]") == [12, 26, 15, 5])
        #expect(try YAML.decode([Int].self, from: "[12]", schema: .failsafe) == [12])
        #expect(try YAML.decode([String?].self, from: "[~, '~']") == [nil, "~"])
        #expect(throws: DecodingError.self) { try YAML.decode([Int].self, from: "[012]", schema: .json) }
        #expect(throws: DecodingError.self) { try YAML.decode([Bool].self, from: "[True]", schema: .json) }
        #expect(throws: DecodingError.self) { try YAML.decode([Int].self, from: "['12']") }
        #expect(throws: DecodingError.self) { try YAML.decode([String].self, from: "[!!int 12]") }
        #expect(try YAML.decode([String].self, from: "[!!str 12, !own 7]") == ["12", "7"])
        #expect(try YAML.decode([Int].self, from: "[!own 7]") == [7])
    }

    @Test func `an alias is the node it means`() throws {
        let points = try YAML.decode([Point].self, from: "- &a {x: 1, y: 2}\n- *a\n")
        #expect(points == [Point(x: 1, y: 2), Point(x: 1, y: 2)])
    }

    indirect enum Tree: Decodable {
        case list([Tree])
        case leaf(String)

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            do {
                self = .leaf(try container.decode(String.self))
            } catch {
                self = .list(try container.decode([Tree].self))
            }
        }
    }

    @Test func `a small text that grows without end is refused`() throws {
        var text = "a: &a [x, x, x, x, x, x, x, x, x, x]\n"
        var previous = "a"
        for name in ["b", "c", "d", "e", "f", "g", "h", "i"] {
            text += "\(name): &\(name) [" + Array(repeating: "*\(previous)", count: 10).joined(separator: ", ") + "]\n"
            previous = name
        }
        #expect(throws: DecodingError.self) { try YAML.decode([String: Tree].self, from: text) }
        #expect(throws: DecodingError.self) { try YAML.decode(Tree.self, from: "&a [*a]") }
        #expect(throws: DecodingError.self) {
            try YAML.decode([Int].self, from: "[1, 2, 3]", limits: .init(nodes: 2))
        }
    }

    @Test func `a type says how it is read and written`() throws {
        let text = try YAML.encode(["span": Span(low: 1, high: 5)])
        #expect(text.contains("span: 1..5"))
        #expect(try YAML.decode([String: Span].self, from: text) == ["span": Span(low: 1, high: 5)])
    }

    @Test func `an integer outside the asked type is an error`() throws {
        #expect(throws: DecodingError.self) { try YAML.decode([Int8].self, from: "[128]") }
        #expect(throws: DecodingError.self) { try YAML.decode([UInt].self, from: "[-1]") }
        #expect(throws: DecodingError.self) { try YAML.decode([Int].self, from: "[9223372036854775808]") }
        #expect(throws: DecodingError.self) { try YAML.decode([Int].self, from: "[1.5]") }
        #expect(throws: DecodingError.self) { try YAML.decode([Int].self, from: "[1e300]") }
        #expect(try YAML.decode([UInt64].self, from: "[18446744073709551615]") == [.max])
        #expect(try YAML.decode([Int128].self, from: "[-170141183460469231731687303715884105728]") == [.min])
        #expect(try YAML.decode([UInt64].self, from: "[0xFFFFFFFFFFFFFFFF]") == [.max])
        let text = try YAML.encode([UInt64.max])
        #expect(!text.contains("!"))
        #expect(try YAML.decode([UInt64].self, from: text) == [.max])
    }

    @Test func `keys that are not text`() throws {
        #expect(try YAML.decode([Int: String].self, from: "1: a\n0x1A: b\n") == [1: "a", 26: "b"])
        #expect(try YAML.decode([Bool: Int].self, from: "true: 1\nfalse: 0\n") == [true: 1, false: 0])
        let points = [Point(x: 1, y: 2): "a"]
        #expect(try YAML.decode([Point: String].self, from: YAML.encode(points)) == points)
        #expect(try YAML.encode([1: "a"]) == "1: a\n")
        #expect(try YAML.decode([String: String].self, from: "1: a\ntrue: b\n") == ["1": "a", "true": "b"])
        #expect(throws: DecodingError.self) { try YAML.decode([String: Int].self, from: "1: 1\n'1': 2\n") }
    }

    @Test func `the options of the writer reach the encoder`() throws {
        let value = ["b": [1], "a": [2]]
        let text = try YAML.encode(
            value,
            dump: .init(serialization: .init(collections: .flow, order: .sorted))
        )
        #expect(text == "{a: [2], b: [1]}\n")
        let indented = try YAML.encode(
            ["a": ["b": 1]],
            dump: .init(presentation: .init(indentation: 4))
        )
        #expect(indented == "a:\n    b: 1\n")
    }

    @Test func `errors hold the coding path, the line and the column`() throws {
        let error = #expect(throws: DecodingError.self) {
            try YAML.decode([String: [Point]].self, from: "points:\n  - x: 1\n    y: two\n")
        }
        guard case .typeMismatch(_, let context) = error else {
            Issue.record("Expected a mismatch, not \(String(describing: error))")
            return
        }
        #expect(context.codingPath.map(\.stringValue) == ["points", "Index 0", "y"])
        #expect(context.underlyingError as? YAML.Source.Location == .init(line: 3, column: 8))

        let refused = #expect(throws: DecodingError.self) { try YAML.decode(Point.self, from: "x: [") }
        guard case .dataCorrupted(let parse) = refused else {
            Issue.record("Expected corrupt data")
            return
        }
        #expect(parse.underlyingError is YAML.Source.Location)

        let own = #expect(throws: DecodingError.self) { try YAML.decode([Span].self, from: "- 1\n- x\n") }
        guard case .dataCorrupted(let custom) = own else {
            Issue.record("Expected corrupt data")
            return
        }
        #expect(custom.underlyingError as? YAML.Source.Location == .init(line: 1, column: 3))

        let unwritable = #expect(throws: EncodingError.self) {
            try YAML.encode(["a": Unwritable()])
        }
        guard case .invalidValue(_, let written) = unwritable else {
            Issue.record("Expected an invalid value")
            return
        }
        #expect(written.codingPath.map(\.stringValue) == ["a"])
    }

    struct Unwritable: Encodable {
        struct Refusal: Swift.Error {}
        func encode(to encoder: any Encoder) throws { throw Refusal() }
    }

    @Test func `example 2 27 is read as a type, and value to text to value`() throws {
        let value = try YAML.decode(Invoice.Value.self, from: Invoice.source)
        #expect(value.invoice == 34843)
        #expect(value.date == "2001-01-23")
        #expect(value.billed == value.shipped)
        #expect(value.billed.address.lines == "458 Walkman Dr.\nSuite #292\n")
        #expect(value.product.map(\.price) == [450, 2392])
        #expect(value.comments == "Late afternoon is best. Backup contact is Nancy Billsmer @ 338-4338.")
        #expect(try YAML.decode(Invoice.Value.self, from: YAML.encode(value)) == value)
    }

    @Test func `example 2 28 is read as a type, and value to text to value`() throws {
        let entries = try YAML.decode(documents: Log.Entry.self, from: Log.source)
        #expect(entries.count == 3)
        #expect(entries[0].time == "2001-11-23 15:01:42 -5")
        #expect(entries[2].stack?.map(\.line) == [23, 58])
        #expect(entries[2].stack?.first?.code == "x = MoreObject(\"345\\n\")\n")
        #expect(try YAML.decode(documents: Log.Entry.self, from: YAML.encode(documents: entries)) == entries)
        #expect(throws: DecodingError.self) { try YAML.decode(Log.Entry.self, from: Log.source) }
    }

    struct Scalars: Codable, Equatable {
        let texts: [String]
        let numbers: [Double]
        let floats: [Float]
        let nothing: [Int?]
        let flags: [Bool]
        let empty: [Int]
        let none: [String: Int]
    }

    @Test func `value to text to value keeps every scalar`() throws {
        let value = Scalars(
            texts: ["", " a ", "null", "~", "true", "12", "1.5", "- a", "a: b", "a #b", "a\nb\n", "\n", "  x\ny", "\t", "é\u{1F600}", "---", "'", "\""],
            numbers: [0, -0.0, 1.5, 1e300, -1e-300, .infinity, -.infinity, 100],
            floats: [0.1, .greatestFiniteMagnitude],
            nothing: [1, nil],
            flags: [true, false],
            empty: [],
            none: [:]
        )
        for schema in [YAML.Compose.Schema.core, .json, .failsafe] {
            let text = try YAML.encode(value, dump: .init(serialization: .init(schema: schema)))
            #expect(try YAML.decode(Scalars.self, from: text, schema: schema) == value)
        }
        let bytes = try YAML.encode(value).utf8.map { Byte($0) }
        #expect(try YAML.decode(Scalars.self, from: bytes) == value)
        #expect(try YAML.decode([Double].self, from: "[.nan]").first?.isNaN == true)
    }
}

extension `Codable Tests` {
    @Test func `an integer of any size is composed as an integer`() throws {
        let graph = try YAML.Compose.graph(
            from: YAML.Parse.events("[+0099999999999999999999, -0, 0x10000000000000000]")
        )
        guard case .sequence(let children) = graph[graph.root]?.kind else {
            Issue.record("Expected a sequence")
            return
        }
        #expect(children.map { graph[$0]?.tag } == [.integer, .integer, .integer])
        #expect(
            children.map { graph[$0]?.kind } == [
                .scalar("99999999999999999999"), .scalar("0"), .scalar("18446744073709551616"),
            ]
        )
    }
}
