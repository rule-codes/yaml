internal import Lexer
internal import Ordinal
internal import Text
public import YAML

extension YAML.Source {
    public struct Location: Swift::Error, Equatable, Hashable, Sendable {
        public let line: UInt
        public let column: UInt

        public init(line: UInt, column: UInt) {
            self.line = line
            self.column = column
        }
    }
}

extension YAML.Source.Location: CustomStringConvertible {
    public var description: String { "line \(line), column \(column)" }
}

extension YAML.Source.Location {
    internal init(_ position: Lexer.Position) {
        self.init(
            line: UInt(position.location.line.underlying),
            column: UInt(bitPattern: Int(bitPattern: position.location.column))
        )
    }
}
