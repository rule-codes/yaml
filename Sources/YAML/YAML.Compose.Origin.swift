package import Lexer

extension YAML.Compose {
    package struct Origin: Sendable {
        package let mark: Lexer.Position
        package let text: String
        package let isImplicit: Bool
    }
}
