import Ordinal
import Tagged

extension YAML.Compose {
    package struct Document: Sendable {
        package let graph: YAML.Representation.Graph
        package let origins: [YAML.Compose.Origin]
    }
}

extension YAML.Compose.Document {
    package func origin(of node: YAML.Representation.Node.Identifier) -> YAML.Compose.Origin {
        origins[Int(bitPattern: node.underlying)]
    }
}
