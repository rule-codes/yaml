internal import YAML

extension YAML.Encoder {
    internal struct Single {
        internal let encoder: YAML.Encoder
    }
}

extension YAML.Encoder.Single: SingleValueEncodingContainer {
    internal var codingPath: [any CodingKey] { encoder.codingPath }

    internal mutating func encodeNil() { encoder.set(.null) }

    internal mutating func encode(_ value: Bool) { encoder.set(.boolean(value)) }

    internal mutating func encode(_ value: String) { encoder.set(.string(value)) }

    internal mutating func encode(_ value: Double) { encoder.set(.floating(value)) }

    internal mutating func encode(_ value: Float) { encoder.set(.floating(value)) }

    internal mutating func encode(_ value: Int) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: Int8) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: Int16) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: Int32) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: Int64) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: Int128) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt8) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt16) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt32) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt64) { encoder.set(.integer(value)) }

    internal mutating func encode(_ value: UInt128) { encoder.set(.integer(value)) }

    internal mutating func encode<T: Swift::Encodable>(_ value: T) throws(EncodingError) {
        try encoder.encoded(value)
    }
}
