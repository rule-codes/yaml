internal import YAML

extension YAML.Encoder.Node {
    internal final class Members {
        internal var entries: [(key: YAML.Encoder.Node, value: YAML.Encoder.Node)] = []
        private var index: [String: YAML.Encoder.Node] = [:]
    }
}

extension YAML.Encoder.Node.Members {
    internal func node(for key: some CodingKey) -> YAML.Encoder.Node {
        if let found = index[key.stringValue] { return found }
        let name = YAML.Encoder.Node()
        name.state = .scalar(key.intValue.map(YAML.Encoder.Scalar.integer) ?? .string(key.stringValue))
        let value = YAML.Encoder.Node()
        index[key.stringValue] = value
        entries.append((name, value))
        return value
    }
}
