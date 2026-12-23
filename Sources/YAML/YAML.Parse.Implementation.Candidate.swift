internal import Lexer

extension YAML.Parse.Implementation {
    struct Candidate {
        let index: Int
        let start: Cursor
        let tabbed: Bool
        var properties = Properties()
    }
}
