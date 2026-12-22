extension YAML {
    @frozen
    public struct Version: Equatable, Hashable {
        public let major: UInt
        public let minor: UInt
    }
}

extension YAML.Version {
    public static let version12 = Self(major: 1, minor: 2)
}
