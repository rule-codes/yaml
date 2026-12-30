internal import Byte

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
            let start = events.count
            events.append(.documentStart(explicit: start > 1, directives: [], mark: mark))
            let implementation = Implementation(graph: graph, limits: limits, options: options)
            try implementation.serialize(into: &events)
            let directives = directives(for: events[start...])
            if !directives.isEmpty {
                events[start] = .documentStart(explicit: start > 1, directives: directives, mark: mark)
            }
            events.append(.documentEnd(explicit: false, mark: mark))
        }
        events.append(.streamEnd(mark))
        return .init(events: events)
    }

    private static func directives(
        for events: ArraySlice<YAML.Serialization.Event>
    ) -> [YAML.Presentation.Directive] {
        var directives: [YAML.Presentation.Directive] = []
        var declared: Set<[Byte]> = []
        for event in events {
            guard let prefix = event.tag?.prefix, declared.insert(prefix.utf8.map(Byte.init(bitPattern:))).inserted
            else { continue }
            directives.append(.tag(handle: "!\(declared.count)!", prefix: prefix))
        }
        return directives
    }
}
