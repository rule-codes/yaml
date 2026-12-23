extension YAML.Present {
    struct Writer {
        private let ending: Break
        private let width: Int?
        var output = String.UnicodeScalarView()
        var column = 0
        var isSpaced = false
        var isOneLine = false

        init(_ options: Options) {
            ending = options.ending
            width = options.width.map { Int(clamping: $0) }
        }
    }
}

extension YAML.Present.Writer {
    var isFull: Bool {
        guard let width, !isOneLine else { return false }
        return column >= width
    }

    mutating func separate() {
        if isSpaced { put(" ") }
        isSpaced = false
    }

    mutating func write(_ text: String) {
        separate()
        put(text)
    }

    mutating func indicate(_ indicator: String) {
        write(indicator)
        isSpaced = true
    }

    mutating func breakLine() {
        switch ending {
        case .lineFeed: output.append("\n")

        case .carriageReturn: output.append("\r")

        case .carriageReturnLineFeed:
            output.append("\r")
            output.append("\n")
        }
        column = 0
        isSpaced = false
    }

    mutating func startLine(at indent: Int) {
        if column > 0 { breakLine() }
        pad(to: indent)
    }

    private mutating func pad(to indent: Int) {
        output.append(contentsOf: repeatElement(" ", count: indent))
        column += indent
    }

    private mutating func put(_ scalar: Unicode.Scalar) {
        output.append(scalar)
        column += 1
    }

    private mutating func put(_ text: String) {
        let scalars = YAML.Present.Scalar.scalars(of: text)
        output.append(contentsOf: scalars)
        column += scalars.count
    }
}

extension YAML.Present.Writer {
    mutating func write(
        _ scalar: YAML.Present.Scalar,
        at indent: Int,
        escape: (Unicode.Scalar) -> String?
    ) {
        separate()
        var isBroken = false
        for (index, current) in scalar.scalars.enumerated() {
            let escaped = escape(current)
            if escaped == nil, current == "\n" {
                if !isBroken { breakLine() }
                breakLine()
                isBroken = true
                continue
            }
            if isBroken { pad(to: indent) }
            isBroken = false
            if let escaped {
                put(escaped)
            } else if isFold(scalar, at: index) {
                breakLine()
                pad(to: indent)
            } else {
                put(current)
            }
        }
        if isBroken { pad(to: indent) }
    }

    mutating func write(
        _ scalar: YAML.Present.Scalar,
        isFolded: Bool,
        indent: Int,
        hint: UInt
    ) {
        let end = scalar.scalars.lastIndex { $0 != "\n" }.map { $0 + 1 } ?? 0
        let trailing = scalar.scalars.count - end
        write(isFolded ? ">" : "|")
        if scalar.scalars.first(where: { $0 != "\n" }) == " " { put(String(hint)) }
        if trailing == 0 { put("-") }
        if trailing > (end > 0 ? 1 : 0) { put("+") }
        breakLine()
        guard end > 0 else {
            for _ in 0..<trailing { breakLine() }
            return
        }
        var isText = false
        for line in scalar.scalars[..<end].split(separator: "\n", omittingEmptySubsequences: false) {
            if !line.isEmpty {
                let isIndented = scalar.isBlank(at: line.startIndex)
                if isFolded, isText, !isIndented { breakLine() }
                isText = !isIndented
                pad(to: indent)
            }
            for (index, current) in zip(line.indices, line) {
                if isFolded, isText, isFold(scalar, at: index) {
                    breakLine()
                    pad(to: indent)
                } else {
                    put(current)
                }
            }
            breakLine()
        }
        for _ in 1..<max(trailing, 1) { breakLine() }
    }

    private func isFold(_ scalar: YAML.Present.Scalar, at index: Int) -> Bool {
        guard let width, !isOneLine, scalar.scalars[index] == " ",
            !scalar.isSeparator(at: index - 1), !scalar.isSeparator(at: index + 1)
        else { return false }
        var end = index + 1
        while !scalar.isSeparator(at: end), column + end - index <= width { end += 1 }
        return column + end - index > width
    }
}
