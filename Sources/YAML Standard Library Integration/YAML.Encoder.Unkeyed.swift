internal import YAML

extension YAML.Encoder {
    internal struct Unkeyed {
        internal let encoder: YAML.Encoder
        internal let elements: YAML.Encoder.Node.Elements
    }
}

extension YAML.Encoder.Unkeyed {
    private func next() -> YAML.Encoder {
        let node = YAML.Encoder.Node()
        let key = YAML.Key(index: elements.nodes.count)
        elements.nodes.append(node)
        return encoder.below(node, at: key)
    }
}

extension YAML.Encoder.Unkeyed: UnkeyedEncodingContainer {
    internal var codingPath: [any CodingKey] { encoder.codingPath }

    internal var count: Int { elements.nodes.count }

    internal mutating func encodeNil() { next().set(.null) }

    internal mutating func encode(_ value: Bool) { next().set(.boolean(value)) }

    internal mutating func encode(_ value: String) { next().set(.string(value)) }

    internal mutating func encode(_ value: Double) { next().set(.floating(value)) }

    internal mutating func encode(_ value: Float) { next().set(.floating(value)) }

    internal mutating func encode(_ value: Int) { next().set(.integer(value)) }

    internal mutating func encode(_ value: Int8) { next().set(.integer(value)) }

    internal mutating func encode(_ value: Int16) { next().set(.integer(value)) }

    internal mutating func encode(_ value: Int32) { next().set(.integer(value)) }

    internal mutating func encode(_ value: Int64) { next().set(.integer(value)) }

    internal mutating func encode(_ value: Int128) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt8) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt16) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt32) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt64) { next().set(.integer(value)) }

    internal mutating func encode(_ value: UInt128) { next().set(.integer(value)) }

    internal mutating func encode<T: Swift::Encodable>(_ value: T) throws(EncodingError) {
        try next().encoded(value)
    }

    internal mutating func nestedContainer<Nested: CodingKey>(
        keyedBy type: Nested.Type
    ) -> KeyedEncodingContainer<Nested> {
        next().container(keyedBy: type)
    }

    internal mutating func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
        next().unkeyedContainer()
    }

    internal mutating func superEncoder() -> any Swift::Encoder { next() }
}
