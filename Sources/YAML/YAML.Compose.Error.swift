public import YAML_YAML

extension YAML.Compose {
    // UNFROZEN: a list of failures that grows with the checks composition makes.
    public enum Error: Swift::Error, Sendable, Equatable {
        case invalidEvent
        case empty
        case undefinedAnchor(YAML.Serialization.Anchor)
        case duplicateAnchor(YAML.Serialization.Anchor)
        case nodeLimit
        case aliasLimit
        case graph(YAML.Representation.Graph.Error)
    }
}
