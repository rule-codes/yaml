extension YAML.Present {
    // UNFROZEN: a set of options that grows with each choice the presentation leaves open.
    public struct Options: Sendable, Equatable {
        public let indentation: UInt
        public let width: UInt?
        public let ending: Break
        public let start: Marker
        public let end: Marker

        public init(
            indentation: UInt = 2,
            width: UInt? = 80,
            ending: Break = .lineFeed,
            start: Marker = .stated,
            end: Marker = .stated
        ) {
            self.indentation = indentation
            self.width = width
            self.ending = ending
            self.start = start
            self.end = end
        }
    }
}

extension YAML.Present.Options {
    public static let `default` = Self()
}

extension YAML.Present.Options: Swift.Hashable {}
