public import YAML_YAML

extension YAML.Parse {
    @frozen
    public enum Construct: Sendable, Equatable {
        case directive
        case tag
        case key
        case document
    }
}
