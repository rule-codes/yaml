public import Byte
internal import Lexer
public import YAML

extension YAML {
    public static func decode<T: Swift::Decodable>(
        _ type: T.Type = T.self,
        from text: String,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default,
        userInfo: [CodingUserInfoKey: some Sendable] = [CodingUserInfoKey: Never]()
    ) throws(DecodingError) -> T {
        let stream = try YAML.Decoder.stream { () throws(YAML.Parse.Error) in
            try YAML.Parse.events(text, limits: limits)
        }
        return try YAML.Decoder.one(type, from: stream, schema: schema, limits: limits, userInfo: userInfo)
    }

    public static func decode<T: Swift::Decodable, Bytes: Swift::Collection<Byte>>(
        _ type: T.Type = T.self,
        from bytes: Bytes,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default,
        userInfo: [CodingUserInfoKey: some Sendable] = [CodingUserInfoKey: Never]()
    ) throws(DecodingError) -> T {
        let stream = try YAML.Decoder.stream { () throws(YAML.Parse.Error) in
            try YAML.Parse.events(bytes, limits: limits)
        }
        return try YAML.Decoder.one(type, from: stream, schema: schema, limits: limits, userInfo: userInfo)
    }

    public static func decode<T: Swift::Decodable>(
        documents type: T.Type,
        from text: String,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default,
        userInfo: [CodingUserInfoKey: some Sendable] = [CodingUserInfoKey: Never]()
    ) throws(DecodingError) -> [T] {
        let stream = try YAML.Decoder.stream { () throws(YAML.Parse.Error) in
            try YAML.Parse.events(text, limits: limits)
        }
        return try YAML.Decoder.all(type, from: stream, schema: schema, limits: limits, userInfo: userInfo)
    }

    public static func decode<T: Swift::Decodable, Bytes: Swift::Collection<Byte>>(
        documents type: T.Type,
        from bytes: Bytes,
        schema: YAML.Compose.Schema = .core,
        limits: YAML.Limits = .default,
        userInfo: [CodingUserInfoKey: some Sendable] = [CodingUserInfoKey: Never]()
    ) throws(DecodingError) -> [T] {
        let stream = try YAML.Decoder.stream { () throws(YAML.Parse.Error) in
            try YAML.Parse.events(bytes, limits: limits)
        }
        return try YAML.Decoder.all(type, from: stream, schema: schema, limits: limits, userInfo: userInfo)
    }
}
