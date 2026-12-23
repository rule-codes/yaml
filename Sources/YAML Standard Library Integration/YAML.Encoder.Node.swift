internal import YAML

extension YAML.Encoder {
    internal final class Node {
        internal var state: State = .empty

        internal init() {}
    }
}

extension YAML.Encoder.Node {
    internal func sequence() -> Elements {
        if case .sequence(let elements) = state { return elements }
        let elements = Elements()
        state = .sequence(elements)
        return elements
    }

    internal func mapping() -> Members {
        if case .mapping(let members) = state { return members }
        let members = Members()
        state = .mapping(members)
        return members
    }

    internal func build(
        into builder: inout YAML.Representation.Graph.Builder
    ) throws(YAML.Representation.Graph.Error) -> YAML.Representation.Node.Identifier {
        let identifier = builder.reserve()
        switch state {
        case .empty:
            try builder.define(identifier, as: .init(tag: .mapping, kind: .mapping([])))

        case .scalar(let scalar):
            try builder.define(identifier, as: .init(tag: scalar.tag, kind: .scalar(scalar.content)))

        case .sequence(let elements):
            var children: [YAML.Representation.Node.Identifier] = []
            children.reserveCapacity(elements.nodes.count)
            for element in elements.nodes {
                children.append(try element.build(into: &builder))
            }
            try builder.define(identifier, as: .init(tag: .sequence, kind: .sequence(children)))

        case .mapping(let members):
            var entries: [YAML.Representation.Mapping.Entry] = []
            entries.reserveCapacity(members.entries.count)
            for member in members.entries {
                let key = try member.key.build(into: &builder)
                entries.append(.init(key: key, value: try member.value.build(into: &builder)))
            }
            try builder.define(identifier, as: .init(tag: .mapping, kind: .mapping(entries)))
        }
        return identifier
    }
}
