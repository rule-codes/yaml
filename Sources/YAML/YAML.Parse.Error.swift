public import Lexer
public import YAML_YAML

extension YAML.Parse {
    // UNFROZEN: a list of failures that grows with the checks the parser makes.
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
