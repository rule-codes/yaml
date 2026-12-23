internal import YAML

extension YAML {
    internal struct Encoder {
        internal let node: YAML.Encoder.Node
        internal let codingPath: [any CodingKey]
        internal let context: YAML.Encoder.Context
    }
}

extension YAML.Encoder: Swift::Encoder {
    internal var userInfo: [CodingUserInfoKey: Any] { context.userInfo }

    internal func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
        KeyedEncodingContainer(YAML.Encoder.Keyed<Key>(encoder: self, members: node.mapping()))
    }

    internal func unkeyedContainer() -> any UnkeyedEncodingContainer {
        YAML.Encoder.Unkeyed(encoder: self, elements: node.sequence())
    }

    internal func singleValueContainer() -> any SingleValueEncodingContainer {
        YAML.Encoder.Single(encoder: self)
    }
}

extension YAML.Encoder {
    internal func below(_ node: YAML.Encoder.Node, at key: any CodingKey) -> YAML.Encoder {
        YAML.Encoder(node: node, codingPath: codingPath + [key], context: context)
    }

    internal func set(_ scalar: YAML.Encoder.Scalar) {
        node.state = .scalar(scalar)
    }

    internal func encoded<T: Swift::Encodable>(_ value: T) throws(EncodingError) {
        guard UInt(codingPath.count) <= context.limits.depth else {
            throw .invalidValue(
                value,
                .init(
                    codingPath: codingPath,
                    debugDescription: "The value is nested deeper than \(context.limits.depth) levels."
                )
            )
        }
        do {
            if let dictionary = value as? any YAML.Encoder.Mapped, try dictionary.encode(into: self) {
                return
            }
            try value.encode(to: self)
        } catch let error as EncodingError {
            throw error
        } catch {
            throw .invalidValue(
                value,
                .init(
                    codingPath: codingPath,
                    debugDescription:
                        "\(T.self) threw an error that was not an EncodingError; "
                        + "it is preserved as the underlying error.",
                    underlyingError: error
                )
            )
        }
    }
}

extension YAML.Encoder {
    internal static func graph<T: Swift::Encodable>(
        of value: T,
        at path: [any CodingKey],
        context: YAML.Encoder.Context
    ) throws(EncodingError) -> YAML.Representation.Graph {
        let node = YAML.Encoder.Node()
        try YAML.Encoder(node: node, codingPath: path, context: context).encoded(value)
        var builder = YAML.Representation.Graph.Builder()
        do throws(YAML.Representation.Graph.Error) {
            let root = try node.build(into: &builder)
            return try builder.finalize(root: root)
        } catch {
            throw .invalidValue(
                value,
                .init(codingPath: path, debugDescription: "The value is not a YAML graph.", underlyingError: error)
            )
        }
    }

    internal static func text(
        of graphs: [YAML.Representation.Graph],
        value: Any,
        context: YAML.Encoder.Context,
        _ serialization: YAML.Serialize.Options,
        _ presentation: YAML.Present.Options
    ) throws(EncodingError) -> String {
        do {
            let stream = try YAML.Serialize.stream(from: graphs, limits: context.limits, options: serialization)
            return try YAML.Present.text(from: stream, limits: context.limits, options: presentation)
        } catch {
            throw .invalidValue(
                value,
                .init(codingPath: [], debugDescription: "The value could not be written: \(error).", underlyingError: error)
            )
        }
    }
}
