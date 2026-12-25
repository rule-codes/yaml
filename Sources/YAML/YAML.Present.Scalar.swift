extension YAML.Present {
    struct Scalar {
        let scalars: [Unicode.Scalar]

        init(_ content: String) {
            scalars = Array(Self.scalars(of: content))
        }
    }
}

extension YAML.Present.Scalar {
    private typealias Reader = YAML.Parse.Implementation

    static func scalars(of text: String) -> some Swift::Collection<Unicode.Scalar> { text.unicodeScalars }

    func style(
        _ style: YAML.Presentation.Style,
        isFlow: Bool,
        isKey: Bool
    ) -> YAML.Presentation.Style {
        if holds(style, isFlow: isFlow, isKey: isKey) { return style }
        return !scalars.contains("\n") && isQuotable ? .singleQuoted : .doubleQuoted
    }

    private func holds(_ style: YAML.Presentation.Style, isFlow: Bool, isKey: Bool) -> Bool {
        switch style {
        case .plain: scalars.isEmpty || isPlain(isFlow: isFlow, isKey: isKey)

        case .singleQuoted: isQuotable

        case .literal, .folded: !isFlow && isPrintable

        case .doubleQuoted, .block, .flow: true
        }
    }

    private var isPrintable: Bool { scalars.allSatisfy { Reader.isPrintable($0) && $0 != "\r" } }

    private var isQuotable: Bool {
        isPrintable
            && scalars.indices.allSatisfy { index in
                scalars[index] != "\n" || !isBlank(at: index - 1) && !isBlank(at: index + 1)
            }
    }

    private func isPlain(isFlow: Bool, isKey: Bool) -> Bool {
        func isEnd(_ index: Int) -> Bool {
            if isKey, index == scalars.count { return false }
            return isSeparator(at: index) || isFlow && Reader.isFlowIndicator(scalars[index])
        }
        guard let first = scalars.first, let last = scalars.last, isQuotable, !isMarker,
            !Self.isSeparator(first), !Self.isSeparator(last)
        else {
            return false
        }
        switch first {
        case "-", "?", ":":
            if isEnd(1) { return false }

        case ",", "[", "]", "{", "}", "#", "&", "*", "!", "|", ">", "'", "\"", "%", "@", "`":
            return false

        default:
            break
        }
        return scalars.indices.allSatisfy { index in
            switch scalars[index] {
            case ":": !isEnd(index + 1)

            case "#": !isSeparator(at: index - 1)

            case ",", "[", "]", "{", "}": !isFlow

            default: true
            }
        }
    }

    private var isMarker: Bool {
        (scalars.starts(with: ["-", "-", "-"]) || scalars.starts(with: [".", ".", "."]))
            && isSeparator(at: 3)
    }

    func isBlank(at index: Int) -> Bool {
        scalars.indices.contains(index) && Reader.isBlank(scalars[index])
    }

    func isSeparator(at index: Int) -> Bool {
        !scalars.indices.contains(index) || Self.isSeparator(scalars[index])
    }

    private static func isSeparator(_ scalar: Unicode.Scalar) -> Bool {
        Reader.isBlank(scalar) || Reader.isBreak(scalar)
    }
}

extension YAML.Present.Scalar {
    static func escape(_ scalar: Unicode.Scalar) -> String? {
        switch scalar {
        case "\"": return "\\\""
        case "\\": return "\\\\"
        case "\0": return "\\0"
        case "\u{07}": return "\\a"
        case "\u{08}": return "\\b"
        case "\t": return "\\t"
        case "\n": return "\\n"
        case "\u{0B}": return "\\v"
        case "\u{0C}": return "\\f"
        case "\r": return "\\r"
        case "\u{1B}": return "\\e"
        case "\u{85}": return "\\N"
        case "\u{2028}": return "\\L"
        case "\u{2029}": return "\\P"
        default: break
        }
        guard !Reader.isPrintable(scalar) else { return nil }
        let digits = String(scalar.value, radix: 16, uppercase: true)
        let isShort = scalar.value <= 0xFF
        return (isShort ? "\\x" : "\\u")
            + String(repeating: "0", count: (isShort ? 2 : 4) - digits.utf8.count) + digits
    }
}
