import Product_Macro

extension YAML.Present {
    // UNFROZEN: a set of options that grows with each choice the presentation leaves open.
    @Memberwise
    public struct Options: Sendable, Equatable {
        @Default(2)
        public let indentation: UInt
        @Default(80)
        public let width: UInt?
        @Default(Break.lineFeed)
        public let ending: Break
        @Default(Marker.stated)
        public let start: Marker
        @Default(Marker.stated)
        public let end: Marker
    }
}

extension YAML.Present.Options {
    public static let `default` = Self()
}

extension YAML.Present.Options: Swift.Hashable {}
