internal import Lexer
public import YAML

extension YAML {
    internal struct Decoder {
        internal let document: YAML.Compose.Document
        internal let node: YAML.Representation.Node.Identifier
        internal let codingPath: [any CodingKey]
        internal let context: YAML.Decoder.Context
    }
}

extension YAML.Decoder: Swift::Decoder {
    internal var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

    internal func container<Key: CodingKey>(
        keyedBy type: Key.Type
    ) throws(DecodingError) -> KeyedDecodingContainer<Key> {
        KeyedDecodingContainer(try YAML.Decoder.Keyed<Key>(self))
    }

    internal func unkeyedContainer() throws(DecodingError) -> any UnkeyedDecodingContainer {
        guard case .sequence(let children) = content.kind else {
            throw mismatch((any UnkeyedDecodingContainer).self)
        }
        return YAML.Decoder.Unkeyed(decoder: self, children: children)
    }

    internal func singleValueContainer() -> any SingleValueDecodingContainer {
        YAML.Decoder.Single(decoder: self)
    }
}

extension YAML.Decoder {
    internal var content: YAML.Representation.Node {
        guard let found = document.graph[node] else { preconditionFailure("a graph without its node") }
        return found
    }

    internal var origin: YAML.Compose.Origin {
        document.origin(of: node)
    }

    internal func below(
        _ child: YAML.Representation.Node.Identifier,
        at key: some CodingKey
    ) throws(DecodingError) -> YAML.Decoder {
        let below = YAML.Decoder(document: document, node: child, codingPath: codingPath + [key], context: context)
        guard UInt(below.codingPath.count) <= context.limits.depth else {
            throw below.corrupt("The value is nested deeper than \(context.limits.depth) levels.")
        }
        try below.spend(1)
        return below
    }

    internal func spend(_ count: Int) throws(DecodingError) {
        context.visited += UInt(count)
        guard context.visited <= context.limits.nodes else {
            throw corrupt("The text stands for more than \(context.limits.nodes) nodes.")
        }
    }
}

extension YAML.Decoder {
    internal static func stream(
        _ parse: () throws(YAML.Parse.Error) -> YAML.Serialization.Stream
    ) throws(DecodingError) -> YAML.Serialization.Stream {
        do throws(YAML.Parse.Error) {
            return try parse()
        } catch {
            throw refusal("The text is not YAML: \(error).", at: error.position, underlying: error)
        }
    }

    private static func documents(
        from stream: YAML.Serialization.Stream,
        schema: YAML.Compose.Schema,
        limits: YAML.Limits
    ) throws(DecodingError) -> [YAML.Compose.Document] {
        do throws(YAML.Compose.Failure) {
            return try YAML.Compose.documents(from: stream, schema: schema, limits: limits)
        } catch {
            throw refusal("The text cannot be composed: \(error.error).", at: error.mark, underlying: error.error)
        }
    }

    private static func refusal(
        _ description: String,
        at position: Lexer.Position?,
        underlying: any Swift::Error
    ) -> DecodingError {
        let location = position.map(YAML.Source.Location.init)
        return .dataCorrupted(
            .init(
                codingPath: [],
                debugDescription: location.map { "\(description) (\($0))" } ?? description,
                underlyingError: location ?? underlying
            )
        )
    }

    internal static func one<T: Swift::Decodable>(
        _ type: T.Type,
        from stream: YAML.Serialization.Stream,
        schema: YAML.Compose.Schema,
        limits: YAML.Limits,
        userInfo: [CodingUserInfoKey: some Sendable]
    ) throws(DecodingError) -> T {
        let documents = try documents(from: stream, schema: schema, limits: limits)
        guard let document = documents.first, documents.count == 1 else {
            throw .dataCorrupted(
                .init(
                    codingPath: [],
                    debugDescription: "Expected one document but the text holds \(documents.count)."
                )
            )
        }
        let context = YAML.Decoder.Context(schema: schema, limits: limits, userInfo: userInfo)
        return try root(of: document, context: context).decoded(type)
    }

    internal static func all<T: Swift::Decodable>(
        _ type: T.Type,
        from stream: YAML.Serialization.Stream,
        schema: YAML.Compose.Schema,
        limits: YAML.Limits,
        userInfo: [CodingUserInfoKey: some Sendable]
    ) throws(DecodingError) -> [T] {
        let documents = try documents(from: stream, schema: schema, limits: limits)
        let context = YAML.Decoder.Context(schema: schema, limits: limits, userInfo: userInfo)
        var values: [T] = []
        values.reserveCapacity(documents.count)
        for (index, document) in documents.enumerated() {
            var decoder = root(of: document, context: context)
            decoder = YAML.Decoder(
                document: document,
                node: decoder.node,
                codingPath: [YAML.Key(index: index)],
                context: context
            )
            values.append(try decoder.decoded(type))
        }
        return values
    }

    private static func root(of document: YAML.Compose.Document, context: YAML.Decoder.Context) -> YAML.Decoder {
        YAML.Decoder(document: document, node: document.graph.root, codingPath: [], context: context)
    }
}

extension YAML.Decoder {
    internal func decoded<T: Swift::Decodable>(_ type: T.Type) throws(DecodingError) -> T {
        do {
            if let dictionary = type as? any YAML.Decoder.Mapped.Type,
                case .mapping(let entries) = content.kind,
                let value = try dictionary.value(of: entries, by: self) as? T
            {
                return value
            }
            return try T(from: self)
        } catch let error as DecodingError {
            throw located(error)
        } catch {
            throw located(
                .dataCorrupted(
                    .init(
                        codingPath: codingPath,
                        debugDescription:
                            "\(type) threw an error that was not a DecodingError; "
                            + "it is preserved as the underlying error.",
                        underlyingError: error
                    )
                )
            )
        }
    }
}
