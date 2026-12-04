internal import Lexer
internal import YAML_Org_YAML

extension YAML.Parse.Implementation.Step {
    /// What a block node keeps while its inline content is parsed.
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
