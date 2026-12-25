public import Byte

extension YAML {
    public enum Parse {}
}

extension YAML.Parse {
    public static func events<C: Swift::Collection>(
        _ bytes: C,
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream where C.Element == Byte {
        var parser = try Implementation(bytes, limits: limits, options: options)
        return try parser.parse()
    }

    public static func events(
        _ source: String,
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream {
        var parser = try Implementation(source, limits: limits, options: options)
        return try parser.parse()
    }
}

extension YAML.Parse.Implementation {
    init<C: Swift::Collection>(
        _ bytes: C,
        limits: YAML.Limits,
        options: YAML.Parse.Options
    ) throws(YAML.Parse.Error) where C.Element == Byte {
        guard UInt(bytes.count) <= limits.inputBytes else { throw .inputLimit }
        let octets = Array(bytes).map(\.underlying)
        let encoding = Encoding(octets)
        self.init(scalars: try encoding.scalars(octets), encoding: encoding, limits: limits, options: options)
    }

    init(
        _ source: String,
        limits: YAML.Limits,
        options: YAML.Parse.Options
    ) throws(YAML.Parse.Error) {
        guard UInt(source.utf8.count) <= limits.inputBytes else { throw .inputLimit }
        self.init(
            scalars: try Encoding.utf8.scalars(source.utf8),
            encoding: .utf8,
            limits: limits,
            options: options
        )
    }
}
