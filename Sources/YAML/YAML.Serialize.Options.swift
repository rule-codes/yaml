extension YAML.Serialize {
    // UNFROZEN: a set of options that grows with each detail the graph does not hold.
    public struct Options: Sendable, Equatable {
        public let schema: YAML.Compose.Schema
        public let collections: Collection
        public let order: Order

        public init(
            schema: YAML.Compose.Schema = .core,
            collections: Collection = .block,
            order: Order = .graph
        ) {
            self.schema = schema
            self.collections = collections
            self.order = order
        }
    }
}

extension YAML.Serialize.Options {
    public static let `default` = Self()
}

extension YAML.Serialize.Options: Swift.Hashable {}
