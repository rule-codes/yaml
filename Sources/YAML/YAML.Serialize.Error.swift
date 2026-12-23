extension YAML.Serialize {
    // UNFROZEN: a list of failures that grows with the checks serialization makes.
    public enum Error: Swift::Error, Equatable {
        case depthLimit
    }
}

extension YAML.Serialize.Error: Swift.Hashable {}
