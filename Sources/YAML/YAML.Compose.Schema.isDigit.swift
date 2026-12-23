extension YAML.Compose.Schema {
    package func resolve(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch identifier {
        case .failsafe:
            return (.string, content)

        case .json:
            return json(content)

        case .core:
            return core(content)
        }
    }

    private func json(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch content {
        case "null": return (.null, "null")

        case "true", "false": return (.boolean, content)

        default: break
        }
        var rest = ArraySlice(content.utf8)
        if rest.first == UInt8(ascii: "-") { rest = rest.dropFirst() }
        guard let first = rest.first, Self.isDigit(first) else { return (.string, content) }
        if first == UInt8(ascii: "0") {
            rest = rest.dropFirst()
        } else {
            _ = Self.digits(&rest)
        }
        if rest.isEmpty { return (.integer, Self.canonical(content)) }
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            _ = Self.digits(&rest)
        }
        guard Self.exponent(&rest), rest.isEmpty, let floating = Double(content) else {
            return (.string, content)
        }
        return (.floating, String(floating))
    }

    private func core(_ content: String) -> (tag: YAML.Tag, content: String) {
        switch content {
        case "null", "Null", "NULL", "~", "": return (.null, "null")

        case "true", "True", "TRUE": return (.boolean, "true")

        case "false", "False", "FALSE": return (.boolean, "false")

        case ".inf", ".Inf", ".INF", "+.inf", "+.Inf", "+.INF":
            return (.floating, String(Double.infinity))

        case "-.inf", "-.Inf", "-.INF": return (.floating, String(-Double.infinity))

        case ".nan", ".NaN", ".NAN": return (.floating, String(Double.nan))

        default: break
        }
        if Self.isDecimal(content) { return (.integer, Self.canonical(content)) }
        if let integer = Self.radix(content, prefix: "0o", digits: "01234567", radix: 8) {
            return (.integer, integer)
        }
        if let integer = Self.radix(
            content,
            prefix: "0x",
            digits: "0123456789abcdefABCDEF",
            radix: 16
        ) {
            return (.integer, integer)
        }
        var rest = ArraySlice(content.utf8)
        if rest.first == UInt8(ascii: "-") || rest.first == UInt8(ascii: "+") {
            rest = rest.dropFirst()
        }
        if rest.first == UInt8(ascii: ".") {
            rest = rest.dropFirst()
            guard Self.digits(&rest) > 0 else { return (.string, content) }
        } else {
            guard Self.digits(&rest) > 0 else { return (.string, content) }
            if rest.first == UInt8(ascii: ".") {
                rest = rest.dropFirst()
                _ = Self.digits(&rest)
            }
        }
        guard Self.exponent(&rest), rest.isEmpty, let floating = Double(content) else {
            return (.string, content)
        }
        return (.floating, String(floating))
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
    }

    private static func digits(_ rest: inout ArraySlice<UInt8>) -> Int {
        let count = rest.prefix(while: isDigit).count
        rest = rest.dropFirst(count)
        return count
    }

    private static func exponent(_ rest: inout ArraySlice<UInt8>) -> Bool {
        guard rest.first == UInt8(ascii: "e") || rest.first == UInt8(ascii: "E") else {
            return true
        }
        rest = rest.dropFirst()
        if rest.first == UInt8(ascii: "-") || rest.first == UInt8(ascii: "+") {
            rest = rest.dropFirst()
        }
        return digits(&rest) > 0
    }

    private static func radix(
        _ content: String,
        prefix: String,
        digits: String,
        radix: Int
    ) -> String? {
        guard content.hasPrefix(prefix) else { return nil }
        let body = content.dropFirst(prefix.count)
        guard !body.isEmpty, body.allSatisfy({ digits.contains($0) }) else { return nil }
        return UInt128(body, radix: radix).map { String($0) } ?? content
    }

    private static func isDecimal(_ content: String) -> Bool {
        var rest = ArraySlice(content.utf8)
        if rest.first == UInt8(ascii: "-") || rest.first == UInt8(ascii: "+") {
            rest = rest.dropFirst()
        }
        return digits(&rest) > 0 && rest.isEmpty
    }

    private static func canonical(_ content: String) -> String {
        let magnitude = content.drop { $0 == "-" || $0 == "+" }.drop { $0 == "0" }
        if magnitude.isEmpty { return "0" }
        return content.first == "-" ? "-" + magnitude : String(magnitude)
    }
}
