public import YAML

extension YAML {
    public static func encode<T: Swift::Encodable>(
        _ value: T,
        limits: YAML.Limits = .default,
        serialization: YAML.Serialize.Options = .default,
        presentation: YAML.Present.Options = .default,
        userInfo: [CodingUserInfoKey: any Sendable] = [:]
    ) throws(EncodingError) -> String {
        let context = YAML.Encoder.Context(limits: limits, userInfo: userInfo)
        let graph = try YAML.Encoder.graph(of: value, at: [], context: context)
        return try YAML.Encoder.text(of: [graph], value: value, context: context, serialization, presentation)
    }

    public static func encode<T: Swift::Encodable>(
        documents values: [T],
        limits: YAML.Limits = .default,
        serialization: YAML.Serialize.Options = .default,
        presentation: YAML.Present.Options = .default,
        userInfo: [CodingUserInfoKey: any Sendable] = [:]
    ) throws(EncodingError) -> String {
        let context = YAML.Encoder.Context(limits: limits, userInfo: userInfo)
        var graphs: [YAML.Representation.Graph] = []
        graphs.reserveCapacity(values.count)
        for (index, value) in values.enumerated() {
            graphs.append(try YAML.Encoder.graph(of: value, at: [YAML.Key(index: index)], context: context))
        }
        return try YAML.Encoder.text(of: graphs, value: values, context: context, serialization, presentation)
    }
}
