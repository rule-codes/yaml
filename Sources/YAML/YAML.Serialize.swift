extension YAML {
    public enum Serialize {}
}

extension YAML.Serialize {
    public static func stream(
        from graph: YAML.Representation.Graph,
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Serialize.Error) -> YAML.Serialization.Stream {
        try stream(from: [graph], limits: limits, options: options)
    }

    public static func stream(
        from graphs: [YAML.Representation.Graph],
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Serialize.Error) -> YAML.Serialization.Stream {
        let mark = Implementation.mark
        var events: [YAML.Serialization.Event] = [.streamStart(mark)]
        for graph in graphs {
            var implementation = Implementation(graph: graph, limits: limits, options: options)
            events.append(.documentStart(explicit: events.count > 1, directives: [], mark: mark))
            events.append(contentsOf: try implementation.serialize())
            events.append(.documentEnd(explicit: false, mark: mark))
        }
        events.append(.streamEnd(mark))
        return .init(events: events)
    }
}
