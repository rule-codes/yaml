extension YAML.Present {
    struct Writer {
        private let ending: Break
        private let width: Int?
        var output = String.UnicodeScalarView()
        private(set) var column = 0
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

    mutating func append(_ other: Self) {
        for scalar in other.output { put(scalar) }
        isSpaced = other.isSpaced
    }

    private mutating func pad(to indent: Int) {
        while column < indent { put(" ") }
    }

    private mutating func put(_ scalar: Unicode.Scalar) {
        output.append(scalar)
        column += 1
    }

    private mutating func put(_ text: String) {
        for scalar in YAML.Present.Scalar.scalars(of: text) { put(scalar) }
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
        var previous: Unicode.Scalar?
        for index in scalar.scalars.indices {
            let current = scalar.scalars[index]
            defer { previous = current }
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
            } else if current == " ", isFold(after: previous, before: scalar.scalars[index...].dropFirst()) {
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
        let trailing = scalar.scalars.reversed().prefix { $0 == "\n" }
        let text = scalar.scalars.dropLast(trailing.count)
        write(isFolded ? ">" : "|")
        if scalar.scalars.first(where: { $0 != "\n" }) == " " { put(String(hint)) }
        if trailing.isEmpty { put("-") }
        if trailing.count > (text.isEmpty ? 0 : 1) { put("+") }
        breakLine()
        guard !text.isEmpty else {
            for _ in trailing { breakLine() }
            return
        }
        var isText = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if !line.isEmpty {
                let isIndented = scalar.isBlank(at: line.startIndex)
                if isFolded, isText, !isIndented { breakLine() }
                isText = !isIndented
                pad(to: indent)
            }
            var previous: Unicode.Scalar?
            for index in line.indices {
                let current = line[index]
                if isFolded, isText, current == " ", isFold(after: previous, before: line[index...].dropFirst()) {
                    breakLine()
                    pad(to: indent)
                } else {
                    put(current)
                }
                previous = current
            }
            breakLine()
        }
        for _ in trailing.dropFirst() { breakLine() }
    }

    private func isFold(after previous: Unicode.Scalar?, before rest: ArraySlice<Unicode.Scalar>) -> Bool {
        guard let width, !isOneLine, let previous, !YAML.Present.Scalar.isSeparator(previous) else { return false }
        let word = rest.prefix { !YAML.Present.Scalar.isSeparator($0) }
        return !word.isEmpty && word.count >= width - column
    }
}
