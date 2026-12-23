public import Lexer

extension YAML.Parse {
    // UNFROZEN: a list of failures that grows with the checks the parser makes.
    public enum Error: Swift::Error, Equatable {
        case inputLimit
        case eventLimit
        case depthLimit
        case scalarLimit
        case keyLimit(Lexer.Position)
        case invalidEncoding(Lexer.Position)
        case unexpectedCharacter(Character, Lexer.Position)
        case unexpectedEnd(Lexer.Position)
        case trailingContent(Lexer.Position)
        case invalidIndentation(Lexer.Position)
        case tabIndentation(Lexer.Position)
        case duplicateDirective(Lexer.Position)
        case unsupportedVersion(YAML.Version, Lexer.Position)
        case undefinedHandle(String, Lexer.Position)
        case invalidTag(Lexer.Position)
    }
}

extension YAML.Parse.Error: Swift.Hashable {}
