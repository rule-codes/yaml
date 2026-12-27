import Product_Macro

extension YAML {
    // UNFROZEN: a set of limits that grows with each resource the parser bounds.
    @Memberwise
    public struct Limits: Sendable, Equatable {

        @Default(16 * 1024 * 1024)
        // swift-linter:disable:next compound identifier
        // REASON: This is the only input limit, so there is no sibling API to group under `input`.
        public let inputBytes: UInt
        @Default(1_000_000)
        public let events: UInt
        @Default(128)
        public let depth: UInt

        @Default(4 * 1024 * 1024)
        // swift-linter:disable:next compound identifier
        // REASON: This is the only scalar limit, so there is no sibling API to group under `scalar`.
        public let scalarLength: UInt
        @Default(1_000_000)
        public let nodes: UInt
        @Default(100_000)
        public let aliases: UInt
    }
}

extension YAML.Limits {
    public static let `default` = Self()
}

extension YAML.Limits {
    package func depth(below depth: UInt) -> UInt? { depth < self.depth ? depth + 1 : nil }

    package static func total(_ total: UInt, adding count: UInt, within limit: UInt) -> UInt? {
        let (sum, isOverflowing) = total.addingReportingOverflow(count)
        return isOverflowing || sum > limit ? nil : sum
    }
}

extension YAML.Limits: Swift.Hashable {}
