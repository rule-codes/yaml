public import YAML_YAML

extension YAML.Parse {
    // UNFROZEN: the constructs the parser does not yet support change as it grows.
    public enum Construct: Sendable, Equatable {
        case directive
        case tag
        case key
        case document
    }
}
