private import Cardinal
internal import Lexer
private import Ordinal
private import Text

extension YAML.Parse.Implementation {
    struct Cursor {
        private let encoding: Encoding
        fileprivate(set) var position = 0
        fileprivate(set) var octet: UInt = 0
        fileprivate(set) var line = 0
        fileprivate(set) var column = 0
        fileprivate(set) var indentation = 0
        fileprivate(set) var isIndenting = true
        fileprivate(set) var isFirst = true

        init(_ encoding: Encoding) {
            self.encoding = encoding
        }
    }
}

extension YAML.Parse.Implementation.Cursor {
    mutating func advance(in scalars: [Unicode.Scalar]) {
        if let scalar = peek(in: scalars) {
            position += 1
            octet += encoding.width(scalar)
            switch scalar {
            case "\r" where peek(in: scalars) == "\n":
                advance(in: scalars)

            case "\n", "\r":
                line += 1
                column = 0
                indentation = 0
                isIndenting = true
                isFirst = true

            case "\u{FEFF}" where column == 0:
                break

            default:
                column += 1
                isIndenting = isIndenting && scalar == " "
                isFirst = isFirst && (scalar == " " || scalar == "\t")
                if isIndenting { indentation += 1 }
            }
        }
    }

    func peek(_ offset: Int = 0, in scalars: [Unicode.Scalar]) -> Unicode.Scalar? {
        let index = position + offset
        return index >= 0 && index < scalars.count ? scalars[index] : nil
    }

    var mark: Lexer.Position {
        .init(
            offset: Text.Position(_unchecked: Ordinal(octet)),
            location: Text.Location(
                line: Text.Line.Number(UInt(line) + 1),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(column) + 1))
            )
        )
    }
}
