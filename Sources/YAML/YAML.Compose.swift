extension YAML {
    public enum Compose {}
}

extension YAML.Compose {
    public static func graph(
        from stream: YAML.Serialization.Stream,
        schema: Schema = .core,
        limits: YAML.Limits = .default
    ) throws(YAML.Compose.Error) -> YAML.Representation.Graph {
        let graphs = try graphs(from: stream, schema: schema, limits: limits)
        guard let graph = graphs.first else { throw .empty }
        guard graphs.count == 1 else { throw .severalDocuments }
        return graph
    }

    public static func graphs(
        from stream: YAML.Serialization.Stream,
        schema: Schema = .core,
        limits: YAML.Limits = .default
    ) throws(YAML.Compose.Error) -> [YAML.Representation.Graph] {
        var implementation = Implementation(events: stream.events, schema: schema, limits: limits)
        return try implementation.compose().map(\.graph)
    }

    package static func documents(
        from stream: YAML.Serialization.Stream,
        schema: Schema,
        limits: YAML.Limits
    ) throws(Failure) -> [Document] {
        var implementation = Implementation(events: stream.events, schema: schema, limits: limits)
        do throws(YAML.Compose.Error) {
            return try implementation.compose()
        } catch {
            throw Failure(error: error, mark: implementation.failure)
        }
    }
}
