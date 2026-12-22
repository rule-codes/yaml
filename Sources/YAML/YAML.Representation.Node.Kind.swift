import Graph
public import Tagged

extension YAML.Representation.Node {
    @frozen
    public enum Kind: Equatable {
        case scalar(String)
        case sequence([Identifier])
        case mapping([YAML.Representation.Mapping.Entry])
    }
}

extension YAML.Representation.Node.Kind: Swift.Hashable {}
