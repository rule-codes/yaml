public import Byte
private import Lexer
private import Ordinal
private import Text
public import YAML_YAML

extension YAML {
    @frozen public enum Parse {}
}

extension YAML.Parse {
    public static func events<C: Swift::Collection>(
        _ bytes: C,
        limits: YAML.Limits = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream where C.Element == Byte {
        guard UInt(bytes.count) <= limits.inputBytes else { throw .inputLimit }
        let storage = bytes.map(\.underlying)

        let source = String(decoding: storage, as: UTF8.self)
        guard Array(source.utf8) == storage else {
            throw .invalidEncoding(
                .init(
                    offset: Text.Position(_unchecked: Ordinal.zero),
                    location: Text.Location(line: 1, column: 1)
                )
            )
        }
        return try events(source, limits: limits)
    }

    public static func events(
        _ source: String,
        limits: YAML.Limits = .default
    ) throws(YAML.Parse.Error) -> YAML.Serialization.Stream {
        let byteCount = source.utf8.count
        guard UInt(byteCount) <= limits.inputBytes else { throw .inputLimit }
        var parser = Implementation(source: source, limits: limits)
        return try parser.parse()
    }
}
