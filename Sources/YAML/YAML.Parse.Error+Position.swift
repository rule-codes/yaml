package import Lexer

extension YAML.Parse.Error {
    package var position: Lexer.Position? {
        switch self {
        case .inputLimit, .eventLimit, .depthLimit, .scalarLimit: nil

        case .keyLimit(let position), .invalidEncoding(let position), .unexpectedCharacter(_, let position),
            .unexpectedEnd(let position), .trailingContent(let position), .invalidIndentation(let position),
            .tabIndentation(let position), .duplicateDirective(let position), .unsupportedVersion(_, let position),
            .undefinedHandle(_, let position), .invalidTag(let position):
            position
        }
    }
}
