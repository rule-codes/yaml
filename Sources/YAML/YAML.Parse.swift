public import Byte

extension YAML {
    public enum Parse {}
}

extension YAML.Parse {
    public static func events<C: Swift::Collection>(
        _ bytes: C,
        limits: YAML.Limits = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream where C.Element == Byte {
        guard UInt(bytes.count) <= limits.inputBytes else { throw .inputLimit }
        let octets = bytes.map(\.underlying)
        let encoding = Implementation.Encoding(octets)
        var parser = Implementation(
            scalars: try encoding.scalars(octets),
            encoding: encoding,
            limits: limits
        )
        return try parser.parse()
    }

    public static func events(
        _ source: String,
        limits: YAML.Limits = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream {
        guard UInt(source.utf8.count) <= limits.inputBytes else { throw .inputLimit }
        var parser = Implementation(
            scalars: try Implementation.Encoding.utf8.scalars(source.utf8),
            encoding: .utf8,
            limits: limits
        )
        return try parser.parse()
    }
}
