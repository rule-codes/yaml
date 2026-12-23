internal import YAML

extension YAML.Encoder {
    internal struct Scalar {
        internal let tag: YAML.Tag
        internal let content: String
    }
}

extension YAML.Encoder.Scalar {
    internal static var null: Self { .init(tag: .null, content: "null") }

    internal static func boolean(_ value: Bool) -> Self { .init(tag: .boolean, content: String(value)) }

    internal static func string(_ value: String) -> Self { .init(tag: .string, content: value) }

    internal static func integer<T: FixedWidthInteger>(_ value: T) -> Self {
        .init(tag: .integer, content: String(value))
    }

    internal static func floating<T: BinaryFloatingPoint & LosslessStringConvertible>(_ value: T) -> Self {
        .init(tag: .floating, content: value.isNaN ? "nan" : String(value))
    }
}
