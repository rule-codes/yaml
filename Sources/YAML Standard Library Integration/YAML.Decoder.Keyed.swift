internal import YAML

extension YAML.Decoder {
    internal struct Keyed<Key: CodingKey> {
        internal let decoder: YAML.Decoder
        internal let names: [YAML.Key]
        internal let index: [String: YAML.Representation.Node.Identifier]

        internal init(_ decoder: YAML.Decoder) throws(DecodingError) {
            guard case .mapping(let entries) = decoder.content.kind else {
                throw decoder.mismatch(KeyedDecodingContainer<Key>.self)
            }
            try decoder.spend(UInt(entries.count))
            var names: [YAML.Key] = []
            var index: [String: YAML.Representation.Node.Identifier] = [:]
            names.reserveCapacity(entries.count)
            index.reserveCapacity(entries.count)
            for entry in entries {
                guard let name = decoder.name(of: entry.key) else {
                    throw decoder.corrupt("A key of the mapping is a collection, which no coding key names.")
                }
                guard index.updateValue(entry.value, forKey: name.stringValue) == nil else {
                    throw decoder.corrupt("Two keys of the mapping are written \(name.stringValue).")
                }
                names.append(name)
            }
            self.decoder = decoder
            self.names = names
            self.index = index
        }
    }
}

extension YAML.Decoder {
    internal func name(of key: YAML.Representation.Node.Identifier) -> YAML.Key? {
        let below = YAML.Decoder(document: document, node: key, codingPath: codingPath, context: context)
        guard case .scalar(let content) = below.content.kind else { return nil }
        let text = below.origin.isImplicit ? below.origin.text : content
        return YAML.Key(
            stringValue: text,
            intValue: below.content.tag == .integer ? Int(content) : nil
        )
    }
}

extension YAML.Decoder.Keyed: KeyedDecodingContainerProtocol {
    internal var codingPath: [any CodingKey] { decoder.codingPath }

    internal var allKeys: [Key] {
        names.compactMap { name in
            Key(stringValue: name.stringValue) ?? name.intValue.flatMap(Key.init(intValue:))
        }
    }

    private func node(for key: Key) -> YAML.Representation.Node.Identifier? {
        if let found = index[key.stringValue] { return found }
        guard let number = key.intValue else { return nil }
        return names.first { $0.intValue == number }.flatMap { index[$0.stringValue] }
    }

    internal func contains(_ key: Key) -> Bool { node(for: key) != nil }

    private func below(_ key: Key) throws(DecodingError) -> YAML.Decoder {
        guard let found = node(for: key) else { throw decoder.missing(key) }
        return try decoder.below(found, at: key)
    }

    internal func decodeNil(forKey key: Key) throws(DecodingError) -> Bool { try below(key).isNull }

    internal func decode(_ type: Bool.Type, forKey key: Key) throws(DecodingError) -> Bool { try below(key).bool() }

    internal func decode(_ type: String.Type, forKey key: Key) throws(DecodingError) -> String {
        try below(key).string()
    }

    internal func decode(_ type: Double.Type, forKey key: Key) throws(DecodingError) -> Double {
        try below(key).floating(type)
    }

    internal func decode(_ type: Float.Type, forKey key: Key) throws(DecodingError) -> Float {
        try below(key).floating(type)
    }

    internal func decode(_ type: Int.Type, forKey key: Key) throws(DecodingError) -> Int {
        try below(key).integer(type)
    }

    internal func decode(_ type: Int8.Type, forKey key: Key) throws(DecodingError) -> Int8 {
        try below(key).integer(type)
    }

    internal func decode(_ type: Int16.Type, forKey key: Key) throws(DecodingError) -> Int16 {
        try below(key).integer(type)
    }

    internal func decode(_ type: Int32.Type, forKey key: Key) throws(DecodingError) -> Int32 {
        try below(key).integer(type)
    }

    internal func decode(_ type: Int64.Type, forKey key: Key) throws(DecodingError) -> Int64 {
        try below(key).integer(type)
    }

    internal func decode(_ type: Int128.Type, forKey key: Key) throws(DecodingError) -> Int128 {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt.Type, forKey key: Key) throws(DecodingError) -> UInt {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt8.Type, forKey key: Key) throws(DecodingError) -> UInt8 {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt16.Type, forKey key: Key) throws(DecodingError) -> UInt16 {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt32.Type, forKey key: Key) throws(DecodingError) -> UInt32 {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt64.Type, forKey key: Key) throws(DecodingError) -> UInt64 {
        try below(key).integer(type)
    }

    internal func decode(_ type: UInt128.Type, forKey key: Key) throws(DecodingError) -> UInt128 {
        try below(key).integer(type)
    }

    internal func decode<T: Swift::Decodable>(_ type: T.Type, forKey key: Key) throws(DecodingError) -> T {
        try below(key).decoded(type)
    }

    internal func nestedContainer<Nested: CodingKey>(
        keyedBy type: Nested.Type,
        forKey key: Key
    ) throws(DecodingError) -> KeyedDecodingContainer<Nested> {
        try below(key).container(keyedBy: type)
    }

    internal func nestedUnkeyedContainer(forKey key: Key) throws(DecodingError) -> any UnkeyedDecodingContainer {
        try below(key).unkeyedContainer()
    }

    internal func superDecoder() throws(DecodingError) -> any Swift::Decoder {
        let key = YAML.Key.super
        guard let found = index[key.stringValue] else { throw decoder.missing(key) }
        return try decoder.below(found, at: key)
    }

    internal func superDecoder(forKey key: Key) throws(DecodingError) -> any Swift::Decoder { try below(key) }
}
