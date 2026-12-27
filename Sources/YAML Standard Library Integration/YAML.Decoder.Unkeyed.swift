internal import YAML

extension YAML.Decoder {
    internal struct Unkeyed {
        internal let decoder: YAML.Decoder
        internal let children: [YAML.Representation.Node.Identifier]
        internal private(set) var currentIndex: Int = 0

        internal init(decoder: YAML.Decoder, children: [YAML.Representation.Node.Identifier]) {
            self.decoder = decoder
            self.children = children
        }
    }
}

extension YAML.Decoder.Unkeyed {
    private func next<T>(_ type: T.Type) throws(DecodingError) -> YAML.Decoder {
        let key = YAML.Key(index: currentIndex)
        guard currentIndex < children.count else {
            throw YAML.Decoder.absent(
                type,
                .init(
                    codingPath: codingPath + [key],
                    debugDescription: "Unkeyed container is at end: \(children.count) element(s) available."
                )
            )
        }
        return try decoder.below(children[currentIndex], at: key)
    }
}

extension YAML.Decoder.Unkeyed: UnkeyedDecodingContainer {
    internal var codingPath: [any CodingKey] { decoder.codingPath }

    internal var count: Int? { children.count }

    internal var isAtEnd: Bool { currentIndex >= children.count }

    internal mutating func decodeNil() throws(DecodingError) -> Bool {
        guard try next(Never?.self).isNull else { return false }
        currentIndex += 1
        return true
    }

    internal mutating func decode(_ type: Bool.Type) throws(DecodingError) -> Bool {
        let value = try next(type).bool()
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: String.Type) throws(DecodingError) -> String {
        let value = try next(type).string()
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Double.Type) throws(DecodingError) -> Double {
        let value = try next(type).floating(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Float.Type) throws(DecodingError) -> Float {
        let value = try next(type).floating(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int.Type) throws(DecodingError) -> Int {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int8.Type) throws(DecodingError) -> Int8 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int16.Type) throws(DecodingError) -> Int16 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int32.Type) throws(DecodingError) -> Int32 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int64.Type) throws(DecodingError) -> Int64 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: Int128.Type) throws(DecodingError) -> Int128 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt.Type) throws(DecodingError) -> UInt {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt8.Type) throws(DecodingError) -> UInt8 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt16.Type) throws(DecodingError) -> UInt16 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt32.Type) throws(DecodingError) -> UInt32 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt64.Type) throws(DecodingError) -> UInt64 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode(_ type: UInt128.Type) throws(DecodingError) -> UInt128 {
        let value = try next(type).integer(type)
        currentIndex += 1
        return value
    }

    internal mutating func decode<T: Swift::Decodable>(_ type: T.Type) throws(DecodingError) -> T {
        let value = try next(type).decoded(type)
        currentIndex += 1
        return value
    }

    internal mutating func nestedContainer<Nested: CodingKey>(
        keyedBy type: Nested.Type
    ) throws(DecodingError) -> KeyedDecodingContainer<Nested> {
        let container = try next(KeyedDecodingContainer<Nested>.self).container(keyedBy: type)
        currentIndex += 1
        return container
    }

    internal mutating func nestedUnkeyedContainer() throws(DecodingError) -> any UnkeyedDecodingContainer {
        let container = try next((any UnkeyedDecodingContainer).self).unkeyedContainer()
        currentIndex += 1
        return container
    }

    internal mutating func superDecoder() throws(DecodingError) -> any Swift::Decoder {
        let below = try next((any Swift::Decoder).self)
        currentIndex += 1
        return below
    }
}
