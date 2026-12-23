internal import YAML

extension YAML.Encoder {
    internal protocol Mapped {
        func encode(into encoder: YAML.Encoder) throws(EncodingError) -> Bool
    }
}

extension Dictionary: YAML.Encoder.Mapped where Key: Encodable, Value: Encodable {
    internal func encode(into encoder: YAML.Encoder) throws(EncodingError) -> Bool {
        guard Key.self == String.self || Key.self == Int.self || !(Key.self is any CodingKeyRepresentable.Type)
        else { return false }
        let members = encoder.node.mapping()
        for (position, element) in self.enumerated() {
            let name = YAML.Encoder.Node()
            let value = YAML.Encoder.Node()
            try encoder.below(name, at: YAML.Key(index: position)).encoded(element.key)
            let key: any CodingKey =
                (element.key as? String).map(YAML.Key.init(stringValue:)) ?? YAML.Key(index: position)
            try encoder.below(value, at: key).encoded(element.value)
            members.entries.append((name, value))
        }
        return true
    }
}
