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
    private static func invalid(_ value: Any, _ context: EncodingError.Context) -> EncodingError {
        .invalidValue(value, context)
    }

    internal func below(_ node: YAML.Encoder.Node, at key: some CodingKey) -> YAML.Encoder {
        YAML.Encoder(node: node, codingPath: codingPath + [key], context: context)
    }

    internal func set(_ scalar: YAML.Encoder.Scalar) {
        node.state = .scalar(scalar)
    }

    internal func encoded<T: Swift::Encodable>(_ value: T) throws(EncodingError) {
        guard UInt(codingPath.count) <= context.limits.depth else {
            throw Self.invalid(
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
            throw Self.invalid(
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
    internal func graph<T: Swift::Encodable>(of value: T) throws(EncodingError) -> YAML.Representation.Graph {
        try encoded(value)
        var builder = YAML.Representation.Graph.Builder()
        do throws(YAML.Representation.Graph.Error) {
            let root = try node.build(into: &builder)
            return try builder.finalize(root: root)
        } catch {
            throw Self.invalid(
                value,
                .init(codingPath: codingPath, debugDescription: "The value is not a YAML graph.", underlyingError: error)
            )
        }
    }

    internal static func text(
        of graphs: [YAML.Representation.Graph],
        value: Any,
        dump: YAML.Dump,
        context: YAML.Encoder.Context
    ) throws(EncodingError) -> String {
        do {
            let stream = try YAML.Serialize.stream(from: graphs, limits: context.limits, options: dump.serialization)
            return try YAML.Present.text(from: stream, limits: context.limits, options: dump.presentation)
        } catch {
            throw Self.invalid(
                value,
                .init(codingPath: [], debugDescription: "The value could not be written: \(error).", underlyingError: error)
            )
        }
    }
}
