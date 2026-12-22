public import Graph
import Index
public import Tagged

extension YAML.Representation {
    @frozen
    public struct Node: Sendable, Equatable {
        public let tag: YAML.Tag
        public let kind: Kind

        public init(tag: YAML.Tag, kind: Kind) {
            self.tag = tag
            self.kind = kind
        }
    }
}

extension YAML.Representation.Node {
    public typealias Identifier = Graph::Graph.Node<Self>
}

extension YAML.Representation.Node.Identifier {
    package func isValid<Element>(in elements: [Element]) -> Bool {
        underlying < Ordinal(UInt(elements.count))
    }

    package func value<Element>(in elements: [Element]) -> Element? {
        isValid(in: elements) ? elements[Int(bitPattern: underlying)] : nil
    }

    package func replace<Element>(_ value: Element, in elements: inout [Element]) -> Bool {
        guard isValid(in: elements) else { return false }
        elements[Int(bitPattern: underlying)] = value
        return true
    }
}

extension YAML.Representation.Node: Swift.Hashable {}
