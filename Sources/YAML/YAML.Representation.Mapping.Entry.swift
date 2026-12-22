import Graph
public import Tagged

extension YAML.Representation.Mapping {
    @frozen
    public struct Entry: Equatable {
        public let key: YAML.Representation.Node.Identifier
        public let value: YAML.Representation.Node.Identifier

        public init(
            key: YAML.Representation.Node.Identifier,
            value: YAML.Representation.Node.Identifier
        ) {
            self.key = key
            self.value = value
        }
    }
}

extension YAML.Representation.Mapping.Entry: Swift.Hashable {}
