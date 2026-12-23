public import Graph
import Index
public import Tagged

extension YAML.Representation {
    public struct Graph: Sendable {
        public let root: Node.Identifier
        private let storage: Graph::Graph.Sequential<Node, Node>

        public init(root: Node.Identifier, nodes: [Node]) throws(Error) {
            guard root.isValid(in: nodes) else { throw .invalidRoot(root) }
            for node in nodes {
                switch node.kind {
                case .scalar:
                    break

                case .sequence(let identifiers):
                    guard identifiers.allSatisfy({ $0.isValid(in: nodes) }) else {
                        throw .invalidReference
                    }

                case .mapping(let entries):
                    guard
                        entries.allSatisfy({
                            $0.key.isValid(in: nodes) && $0.value.isValid(in: nodes)
                        })
                    else { throw .invalidReference }
                }
            }
            for node in nodes {
                guard case .mapping(let entries) = node.kind else { continue }
                for (position, entry) in entries.enumerated() {
                    for earlier in entries[..<position]
                    where Self.equal(earlier.key, entry.key, in: nodes) {
                        throw .duplicateKey(entry.key)
                    }
                }
            }
            var builder = Graph::Graph.Sequential<Node, Node>.Builder()
            for node in nodes {
                _ = builder.allocate(node)
            }
            self.root = root
            self.storage = builder.build()
        }
    }
}

extension YAML.Representation.Graph {
    private typealias Lookup = (YAML.Representation.Node.Identifier) -> YAML.Representation.Node?

    private static func equal(
        _ left: YAML.Representation.Node.Identifier,
        _ right: YAML.Representation.Node.Identifier,
        in nodes: [YAML.Representation.Node]
    ) -> Bool {
        var assumed: [(YAML.Representation.Node.Identifier, YAML.Representation.Node.Identifier)] = []
        return left == right
            || equal(left, right, lhs: { $0.value(in: nodes) }, rhs: { $0.value(in: nodes) }, assuming: &assumed)
    }

    private static func equal(
        _ left: YAML.Representation.Node.Identifier,
        _ right: YAML.Representation.Node.Identifier,
        lhs: Lookup,
        rhs: Lookup,
        assuming assumed: inout [(YAML.Representation.Node.Identifier, YAML.Representation.Node.Identifier)]
    ) -> Bool {
        if assumed.contains(where: { $0.0 == left && $0.1 == right }) {
            return true
        }
        guard let first = lhs(left), let second = rhs(right), first.tag == second.tag else {
            return false
        }
        let mark = assumed.count
        assumed.append((left, right))
        let result: Bool
        switch (first.kind, second.kind) {
        case (.scalar(let a), .scalar(let b)):
            result = a == b

        case (.sequence(let a), .sequence(let b)):
            result =
                a.count == b.count
                && zip(a, b).allSatisfy { equal($0, $1, lhs: lhs, rhs: rhs, assuming: &assumed) }

        case (.mapping(let a), .mapping(let b)):
            result =
                a.count == b.count
                && matches(a, b, lhs: lhs, rhs: rhs, assuming: &assumed)

        default:
            result = false
        }
        if !result {
            assumed.removeSubrange(mark...)
        }
        return result
    }

    private struct Signature: Hashable {
        let tag: YAML.Tag
        let shape: Int
        let text: String
        let count: Int
    }

    private static func signature(
        _ identifier: YAML.Representation.Node.Identifier,
        lookup: Lookup
    ) -> Signature? {
        guard let node = lookup(identifier) else { return nil }
        switch node.kind {
        case .scalar(let text): return Signature(tag: node.tag, shape: 0, text: text, count: 0)
        case .sequence(let items): return Signature(tag: node.tag, shape: 1, text: "", count: items.count)
        case .mapping(let entries): return Signature(tag: node.tag, shape: 2, text: "", count: entries.count)
        }
    }

    private static func matches(
        _ a: [YAML.Representation.Mapping.Entry],
        _ b: [YAML.Representation.Mapping.Entry],
        lhs: Lookup,
        rhs: Lookup,
        assuming assumed: inout [(YAML.Representation.Node.Identifier, YAML.Representation.Node.Identifier)]
    ) -> Bool {
        var buckets: [Signature: [YAML.Representation.Mapping.Entry]] = [:]
        for entry in b {
            if let key = signature(entry.key, lookup: rhs) {
                buckets[key, default: []].append(entry)
            }
        }
        for x in a {
            guard let key = signature(x.key, lookup: lhs), let candidates = buckets[key] else {
                return false
            }
            var found = false
            for y in candidates {
                if equal(x.key, y.key, lhs: lhs, rhs: rhs, assuming: &assumed)
                    && equal(x.value, y.value, lhs: lhs, rhs: rhs, assuming: &assumed)
                {
                    found = true
                    break
                }
            }
            if !found { return false }
        }
        return true
    }
}

extension YAML.Representation.Graph {
    public subscript(
        identifier: YAML.Representation.Node.Identifier
    ) -> YAML.Representation.Node? {
        guard identifier < storage.count.map(Ordinal.init) else {
            return nil
        }
        return storage[identifier]
    }
}

extension YAML.Representation.Graph: Swift.Equatable {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        var assumed: [(YAML.Representation.Node.Identifier, YAML.Representation.Node.Identifier)] = []
        return equal(lhs.root, rhs.root, lhs: { lhs[$0] }, rhs: { rhs[$0] }, assuming: &assumed)
    }
}

extension YAML.Representation.Graph: Swift.Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(Self.signature(root, lookup: { self[$0] }))
    }
}
