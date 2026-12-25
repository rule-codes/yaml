internal import YAML

extension YAML.Encoder {
    internal struct Keyed<Key: CodingKey> {
        internal let encoder: YAML.Encoder
        internal let members: YAML.Encoder.Node.Members
    }
}

extension YAML.Encoder.Keyed {
    private func child(_ key: some CodingKey) -> YAML.Encoder {
        encoder.below(members.node(for: key), at: key)
    }
}

extension YAML.Encoder.Keyed: KeyedEncodingContainerProtocol {
    internal var codingPath: [any CodingKey] { encoder.codingPath }

    internal mutating func encodeNil(forKey key: Key) { child(key).set(.null) }

    internal mutating func encode(_ value: Bool, forKey key: Key) { child(key).set(.boolean(value)) }

    internal mutating func encode(_ value: String, forKey key: Key) { child(key).set(.string(value)) }

    internal mutating func encode(_ value: Double, forKey key: Key) { child(key).set(.floating(value)) }

    internal mutating func encode(_ value: Float, forKey key: Key) { child(key).set(.floating(value)) }

    internal mutating func encode(_ value: Int, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: Int8, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: Int16, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: Int32, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: Int64, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: Int128, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt8, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt16, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt32, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt64, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode(_ value: UInt128, forKey key: Key) { child(key).set(.integer(value)) }

    internal mutating func encode<T: Swift::Encodable>(_ value: T, forKey key: Key) throws(EncodingError) {
        try child(key).encoded(value)
    }

    internal mutating func nestedContainer<Nested: CodingKey>(
        keyedBy type: Nested.Type,
        forKey key: Key
    ) -> KeyedEncodingContainer<Nested> {
        child(key).container(keyedBy: type)
    }

    internal mutating func nestedUnkeyedContainer(forKey key: Key) -> any UnkeyedEncodingContainer {
        child(key).unkeyedContainer()
    }

    internal mutating func superEncoder() -> any Swift::Encoder { child(YAML.Key.super) }

    internal mutating func superEncoder(forKey key: Key) -> any Swift::Encoder { child(key) }
}
