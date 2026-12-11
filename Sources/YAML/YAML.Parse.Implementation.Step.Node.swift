internal import Lexer
internal import YAML_YAML

extension YAML.Parse.Implementation.Step {
    struct Node {
        let parent: Int
        let depth: Int
        let collections: Bool
        let anchor: YAML.Serialization.Anchor?
        let index: Int
        let start: Lexer.Position
        let line: Int
        let indent: Int
        let tabbed: Bool
    }
}
