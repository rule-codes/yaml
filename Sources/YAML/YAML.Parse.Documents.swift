public import Byte

extension YAML.Parse {
    public struct Documents {
        private var parser: Implementation
        private var failure: YAML.Parse.Error?

        public init(
            _ source: String,
            limits: YAML.Limits = .default,
            options: Options = .default
        ) throws(YAML.Parse.Error) {
            parser = try Implementation(source, limits: limits, options: options)
        }

        public init<C: Swift::Collection>(
            _ bytes: C,
            limits: YAML.Limits = .default,
            options: Options = .default
        ) throws(YAML.Parse.Error) where C.Element == Byte {
            parser = try Implementation(bytes, limits: limits, options: options)
        }
    }
}

extension YAML.Parse.Documents {
    public mutating func next() throws(YAML.Parse.Error) -> [YAML.Serialization.Event]? {
        if let failure { throw failure }
        do throws(YAML.Parse.Error) {
            guard try parser.parseNext() else { return nil }
        } catch {
            failure = error
            throw error
        }
        return parser.release()
    }

    public var unfinished: [YAML.Serialization.Event] { failure == nil ? [] : parser.output }
}

extension YAML.Parse.Implementation {
    fileprivate mutating func release() -> [YAML.Serialization.Event] {
        defer { output = [] }
        released += output.count
        return output
    }
}
