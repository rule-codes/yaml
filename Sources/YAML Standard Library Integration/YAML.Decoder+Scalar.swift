internal import YAML

extension YAML.Decoder {
    private func typed<T>(_ type: T.Type) throws(DecodingError) -> (tag: YAML.Tag, content: String) {
        guard case .scalar(let text) = content.kind else { throw mismatch(type) }
        switch content.tag {
        case .local, .global:
            return YAML.Compose.Schema.core.resolve(text)

        default:
            if context.schema == .failsafe, origin.isImplicit {
                return YAML.Compose.Schema.core.resolve(text)
            }
            return (content.tag, text)
        }
    }

    internal var isNull: Bool { content.tag == .null }

    internal func string() throws(DecodingError) -> String {
        guard case .scalar(let text) = content.kind else { throw mismatch(String.self) }
        switch content.tag {
        case .string, .local, .global:
            return text

        case .null:
            throw mismatch(String.self)

        default:
            guard origin.isImplicit else { throw mismatch(String.self) }
            return origin.text
        }
    }

    internal func bool() throws(DecodingError) -> Bool {
        let scalar = try typed(Bool.self)
        guard scalar.tag == .boolean else { throw mismatch(Bool.self) }
        switch scalar.content {
        case "true": return true

        case "false": return false

        default: throw corrupt("\(scalar.content) is tagged as a boolean and is not one.")
        }
    }

    internal func integer<T: FixedWidthInteger>(_ type: T.Type) throws(DecodingError) -> T {
        let scalar = try typed(type)
        guard scalar.tag == .integer || scalar.tag == .floating else { throw mismatch(type) }
        var digits = Substring(origin.text)
        var radix = 10
        if digits.hasPrefix("0x") {
            (digits, radix) = (digits.dropFirst(2), 16)
        } else if digits.hasPrefix("0o") {
            (digits, radix) = (digits.dropFirst(2), 8)
        }
        let unsigned = digits.first == "-" || digits.first == "+" ? digits.dropFirst() : digits
        if !unsigned.isEmpty, unsigned.allSatisfy({ $0.isASCII && $0.hexDigitValue.map { $0 < radix } == true }) {
            guard let value = T(digits, radix: radix) else {
                throw corrupt("The number \(origin.text) does not fit in \(type).")
            }
            return value
        }
        guard scalar.tag == .floating, let number = Double(scalar.content) else {
            throw corrupt("\(origin.text) is tagged as an integer and is not one.")
        }
        guard number.isFinite, number == number.rounded() else {
            throw corrupt("The number \(origin.text) is not a \(type) without cutting its fraction.")
        }
        guard number.magnitude <= 0x20_0000_0000_0000, let value = T(exactly: number) else {
            throw corrupt("The number \(origin.text) does not fit in \(type).")
        }
        return value
    }

    internal func floating<T: BinaryFloatingPoint & LosslessStringConvertible>(
        _ type: T.Type
    ) throws(DecodingError) -> T {
        let scalar = try typed(type)
        guard scalar.tag == .floating || scalar.tag == .integer else { throw mismatch(type) }
        switch scalar.content {
        case "inf", ".inf", ".Inf", ".INF", "+.inf", "+.Inf", "+.INF": return .infinity

        case "-inf", "-.inf", "-.Inf", "-.INF": return -.infinity

        case "nan", ".nan", ".NaN", ".NAN": return .nan

        default: break
        }
        guard let number = T(origin.text) ?? T(scalar.content) else {
            throw corrupt("\(origin.text) is tagged as a number and is not one.")
        }
        guard number.isFinite else { throw corrupt("The number \(origin.text) does not fit in \(type).") }
        return number
    }
}
