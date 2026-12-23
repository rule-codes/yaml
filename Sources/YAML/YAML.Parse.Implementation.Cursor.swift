private import Cardinal
internal import Lexer
private import Ordinal
private import Text

extension YAML.Parse.Implementation {
    struct Cursor {
        var position = 0
        var octet = 0
        var line = 0
        var column = 0
        var indentation = 0
        var isIndenting = true
        var isFirst = true
    }
}

extension YAML.Parse.Implementation.Cursor {
    mutating func advance(
        in scalars: [Unicode.Scalar],
        _ encoding: YAML.Parse.Implementation.Encoding
    ) {
        let scalar = scalars[position]
        position += 1
        octet += encoding.width(scalar)
        if scalar == "\n" || scalar == "\r" {
            if scalar == "\r", position < scalars.count, scalars[position] == "\n" {
                position += 1
                octet += encoding.width(scalar)
            }
            self = Self(position: position, octet: octet, line: line + 1)
        } else if scalar == "\u{FEFF}", column == 0 {
            return
        } else {
            column += 1
            isIndenting = isIndenting && scalar == " "
            isFirst = isFirst && (scalar == " " || scalar == "\t")
            if isIndenting { indentation += 1 }
        }
    }

    var mark: Lexer.Position {
        .init(
            offset: Text.Position(_unchecked: Ordinal(UInt(octet))),
            location: Text.Location(
                line: Text.Line.Number(UInt(line + 1)),
                column: Text.Line.Column(_unchecked: Cardinal(UInt(column + 1)))
            )
        )
    }
}
