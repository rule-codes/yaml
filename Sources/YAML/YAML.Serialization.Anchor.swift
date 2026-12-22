extension YAML.Serialization {
    @frozen
    public struct Anchor: Equatable, Hashable {
        public let name: String

        public init(_ name: String) {
            self.name = name
        }
    }
}
