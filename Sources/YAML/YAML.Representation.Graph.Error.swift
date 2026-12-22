import Graph
public import Tagged

extension YAML.Representation.Graph {
    // UNFROZEN: a list of failures that grows with the checks the graph makes.
    public enum Error: Swift::Error, Equatable {
        case invalidRoot(YAML.Representation.Node.Identifier)
        case invalidReference
        case incompleteNode(YAML.Representation.Node.Identifier)
        case duplicateDefinition(YAML.Representation.Node.Identifier)
        case duplicateKey(YAML.Representation.Node.Identifier)
    }
}

extension YAML.Representation.Graph.Error: Swift.Hashable {}
