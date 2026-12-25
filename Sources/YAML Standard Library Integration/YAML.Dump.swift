public import YAML

extension YAML {
    // UNFROZEN: a set of options that grows with each step of a dump that takes options.
    public struct Dump: Sendable, Equatable {
        public let serialization: YAML.Serialize.Options
        public let presentation: YAML.Present.Options

        public init(
            serialization: YAML.Serialize.Options = .default,
            presentation: YAML.Present.Options = .default
        ) {
            self.serialization = serialization
            self.presentation = presentation
        }
    }
}

extension YAML.Dump {
    public static let `default` = Self()
}

extension YAML.Dump: Swift.Hashable {}
