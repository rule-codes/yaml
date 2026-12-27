internal import Lexer
internal import YAML

extension YAML.Decoder {
    private static func mismatched(_ type: Any.Type, _ context: DecodingError.Context) -> DecodingError {
        .typeMismatch(type, context)
    }

    internal static func absent(_ type: Any.Type, _ context: DecodingError.Context) -> DecodingError {
        .valueNotFound(type, context)
    }

    private static func unkeyed(_ key: some CodingKey, _ context: DecodingError.Context) -> DecodingError {
        .keyNotFound(key, context)
    }

    internal static func corrupted(_ context: DecodingError.Context) -> DecodingError {
        .dataCorrupted(context)
    }
}

extension YAML.Decoder {
    private var location: YAML.Source.Location { .init(origin.mark) }

    private func context(_ description: String) -> DecodingError.Context {
        .init(
            codingPath: codingPath,
            debugDescription: "\(description) (\(location))",
            underlyingError: location
        )
    }

    private var found: String {
        switch content.kind {
        case .sequence: "a sequence"

        case .mapping: "a mapping"

        case .scalar:
            switch content.tag {
            case .null: "null"

            case .boolean: "a boolean"

            case .integer, .floating: "a number"

            default: "text"
            }
        }
    }

    internal func mismatch<T>(_ type: T.Type) -> DecodingError {
        let context = context("Expected to decode \(type) but found \(found) instead.")
        if content.tag == .null { return Self.absent(type, context) }
        return Self.mismatched(type, context)
    }

    internal func corrupt(_ description: String) -> DecodingError {
        Self.corrupted(context(description))
    }

    internal func missing(_ key: some CodingKey) -> DecodingError {
        Self.unkeyed(key, context("No value associated with key \(key.stringValue)."))
    }

    internal func located(_ error: DecodingError) -> DecodingError {
        func placed(_ context: DecodingError.Context) -> DecodingError.Context? {
            guard context.underlyingError == nil else { return nil }
            return .init(
                codingPath: context.codingPath,
                debugDescription: "\(context.debugDescription) (\(location))",
                underlyingError: location
            )
        }
        if case .typeMismatch(let type, let context) = error, let context = placed(context) {
            return Self.mismatched(type, context)
        }
        if case .valueNotFound(let type, let context) = error, let context = placed(context) {
            return Self.absent(type, context)
        }
        if case .keyNotFound(let key, let context) = error, let context = placed(context) {
            return Self.unkeyed(key, context)
        }
        if case .dataCorrupted(let context) = error, let context = placed(context) {
            return Self.corrupted(context)
        }
        return error
    }
}
