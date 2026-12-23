extension YAML.Present {
    // UNFROZEN: a list of failures that grows with the checks the presentation makes.
    public enum Error: Swift::Error, Equatable {
        case invalidIndentation(UInt)
        case unexpectedEvent(index: Int)
        case unexpectedEnd
        case depthLimit
        case emptyNode(index: Int)
        case invalidStyle(YAML.Presentation.Style, index: Int)
        case invalidAnchor(YAML.Serialization.Anchor)
        case undefinedAnchor(YAML.Serialization.Anchor)
        case invalidTag(YAML.Tag)
        case invalidDirective(YAML.Presentation.Directive)
    }
}

extension YAML.Present.Error: Swift.Hashable {}
