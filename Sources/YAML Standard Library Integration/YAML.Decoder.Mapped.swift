internal import YAML

extension YAML.Decoder {
    internal protocol Mapped {
        static func value(
            of entries: [YAML.Representation.Mapping.Entry],
            by decoder: YAML.Decoder
        ) throws(DecodingError) -> Self?
    }
}

extension Dictionary: YAML.Decoder.Mapped where Key: Decodable, Value: Decodable {
    internal static func value(
        of entries: [YAML.Representation.Mapping.Entry],
        by decoder: YAML.Decoder
    ) throws(DecodingError) -> Self? {
        guard Key.self == String.self || Key.self == Int.self || !(Key.self is any CodingKeyRepresentable.Type)
        else { return nil }
        var values = Self(minimumCapacity: entries.count)
        for (index, entry) in entries.enumerated() {
            let position = YAML.Key(index: index)
            let key = try decoder.below(entry.key, at: position).decoded(Key.self)
            let value = try decoder.below(entry.value, at: decoder.name(of: entry.key) ?? position)
            guard values[key] == nil else {
                throw value.corrupt("Two keys of the mapping are read as \(key).")
            }
            values[key] = try value.decoded(Value.self)
        }
        return values
    }
}
