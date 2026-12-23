package import Lexer

extension YAML.Compose {
    package struct Failure: Swift::Error {
        package let error: YAML.Compose.Error
        package let mark: Lexer.Position?
    }
}
