extension YAML {
    // UNFROZEN: the tag repository names more types than the core schema holds.
    public enum Tag: Sendable, Equatable, Hashable {
        case nonSpecific
        case string
        case sequence
        case mapping
        case null
        case boolean
        case integer
        case floating
        case local(String)
        case global(String)
    }
}

extension YAML.Tag {
    static let repository = "tag:yaml.org,2002:"

    init(_ text: String) {
        switch text {
        case Self.repository + "str": self = .string

        case Self.repository + "seq": self = .sequence

        case Self.repository + "map": self = .mapping

        case Self.repository + "null": self = .null

        case Self.repository + "bool": self = .boolean

        case Self.repository + "int": self = .integer

        case Self.repository + "float": self = .floating

        default: self = text.utf8.first == UInt8(ascii: "!") ? .local(text) : .global(text)
        }
    }

    var text: String? {
        switch self {
        case .nonSpecific: nil

        case .string: Self.repository + "str"

        case .sequence: Self.repository + "seq"

        case .mapping: Self.repository + "map"

        case .null: Self.repository + "null"

        case .boolean: Self.repository + "bool"

        case .integer: Self.repository + "int"

        case .floating: Self.repository + "float"

        case .local(let text), .global(let text): text
        }
    }

    var prefix: String? {
        guard case .global(let text) = self, text.utf8.first != UInt8(ascii: "!"),
            !text.utf8.starts(with: Self.repository.utf8), !YAML.Parse.Implementation.isVerbatim(text)
        else { return nil }
        let octets = text.utf8.dropLast()
        if let end = octets.lastIndex(where: { $0 == UInt8(ascii: ":") || $0 == UInt8(ascii: "/") }) {
            return String(text[...end])
        }
        return text.utf8.dropFirst().firstIndex { !UTF8.isContinuation($0) }.map { String(text[..<$0]) }
    }
}
