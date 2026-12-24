extension YAML.Parse {
    // UNFROZEN: a set of options that grows with each departure from the standard that readers allow.
    public struct Options: Sendable, Equatable {
        public let continuation: Continuation
        public let comment: Comment
        public let verbatim: Verbatim
        public let anchor: Name

        public init(
            continuation: Continuation = .indented,
            comment: Comment = .separated,
            verbatim: Verbatim = .tag,
            anchor: Name = .text
        ) {
            self.continuation = continuation
            self.comment = comment
            self.verbatim = verbatim
            self.anchor = anchor
        }
    }
}

extension YAML.Parse.Options {
    public static let `default` = Self()
}

extension YAML.Parse.Options: Swift.Hashable {}
