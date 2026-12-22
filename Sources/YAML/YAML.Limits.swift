extension YAML {
    // UNFROZEN: a set of limits that grows with each resource the parser bounds.
    public struct Limits: Sendable, Equatable {

        // swift-linter:disable:next compound identifier
        // REASON: This is the only input limit, so there is no sibling API to group under `input`.
        public let inputBytes: UInt
        public let events: UInt
        public let depth: UInt

        // swift-linter:disable:next compound identifier
        // REASON: This is the only scalar limit, so there is no sibling API to group under `scalar`.
        public let scalarLength: UInt
        public let nodes: UInt
        public let aliases: UInt

        public init(
            inputBytes: UInt = 16 * 1024 * 1024,
            events: UInt = 1_000_000,
            depth: UInt = 128,
            scalarLength: UInt = 4 * 1024 * 1024,
            nodes: UInt = 1_000_000,
            aliases: UInt = 100_000
        ) {
            self.inputBytes = inputBytes
            self.events = events
            self.depth = depth
            self.scalarLength = scalarLength
            self.nodes = nodes
            self.aliases = aliases
        }
    }
}

extension YAML.Limits {
    public static let `default` = Self()
}

extension YAML.Limits: Swift.Hashable {}
