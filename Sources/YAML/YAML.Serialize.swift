extension YAML {
    public enum Serialize {}
}

extension YAML.Serialize {
    public static func stream(
        from graph: YAML.Representation.Graph,
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Serialize.Error) -> YAML.Serialization.Stream {
        try stream(over: CollectionOfOne(graph), limits: limits, options: options)
    }

    public static func stream(
        from graphs: [YAML.Representation.Graph],
        limits: YAML.Limits = .default,
        options: Options = .default
    ) throws(YAML.Serialize.Error) -> YAML.Serialization.Stream {
        try stream(over: graphs, limits: limits, options: options)
    }

    private static func stream(
        over graphs: some Swift::Sequence<YAML.Representation.Graph>,
        limits: YAML.Limits,
        options: Options
    ) throws(YAML.Serialize.Error) -> YAML.Serialization.Stream {
        let mark = Implementation.mark
        var events: [YAML.Serialization.Event] = [.streamStart(mark)]
        for graph in graphs {
            events.append(.documentStart(explicit: events.count > 1, directives: [], mark: mark))
            let implementation = Implementation(graph: graph, output: consume events, limits: limits, options: options)
            events = try implementation.serialize()
            events.append(.documentEnd(explicit: false, mark: mark))
        }
        events.append(.streamEnd(mark))
        return .init(events: events)
    }
}
