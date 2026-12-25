internal import Lexer
internal import YAML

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
        if content.tag == .null { return .valueNotFound(type, context) }
        return .typeMismatch(type, context)
    }

    internal func corrupt(_ description: String) -> DecodingError {
        .dataCorrupted(context(description))
    }

    internal func missing(_ key: some CodingKey) -> DecodingError {
        .keyNotFound(key, context("No value associated with key \(key.stringValue)."))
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
        switch error {
        case .typeMismatch(let type, let context):
            return placed(context).map { .typeMismatch(type, $0) } ?? error

        case .valueNotFound(let type, let context):
            return placed(context).map { .valueNotFound(type, $0) } ?? error

        case .keyNotFound(let key, let context):
            return placed(context).map { .keyNotFound(key, $0) } ?? error

        case .dataCorrupted(let context):
            return placed(context).map { .dataCorrupted($0) } ?? error

        @unknown default:
            return error
        }
    }
}
