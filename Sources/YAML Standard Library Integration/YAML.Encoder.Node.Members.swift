internal import YAML

extension YAML.Encoder.Node {
    internal final class Members {
        internal var entries: [(key: YAML.Encoder.Node, value: YAML.Encoder.Node)] = []
        private var index: [String: Int] = [:]
    }
}

extension YAML.Encoder.Node.Members {
    internal func node(for key: some CodingKey) -> YAML.Encoder.Node {
        if let found = index[key.stringValue] { return entries[found].value }
        let name = YAML.Encoder.Node()
        name.state = .scalar(key.intValue.map(YAML.Encoder.Scalar.integer) ?? .string(key.stringValue))
        let value = YAML.Encoder.Node()
        index[key.stringValue] = entries.count
        entries.append((name, value))
        return value
    }
}
