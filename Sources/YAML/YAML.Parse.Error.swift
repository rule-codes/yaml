public import Lexer
public import YAML_Standard

extension YAML.Parse {
    @frozen
    public enum Error: Swift::Error, Sendable, Equatable {
        case inputLimit
        case eventLimit
        case depthLimit
        case scalarLimit
        case invalidEncoding(Lexer.Position)
        case unexpectedCharacter(Character, Lexer.Position)
        case unexpectedEnd(Lexer.Position)
        case trailingContent(Lexer.Position)
        case invalidIndentation(Lexer.Position)
        case tabIndentation(Lexer.Position)
        case unsupported(YAML.Parse.Construct, Lexer.Position)
    }
}
