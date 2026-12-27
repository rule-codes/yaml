internal import Lexer

extension YAML.Parse.Implementation {
    enum Encoding {
        case utf8
        case utf16(big: Bool)
        case utf32(big: Bool)
    }
}

extension YAML.Parse.Implementation.Encoding {
    init(_ octets: [UInt8]) {
        func first(_ index: Int) -> UInt8? { index >= 0 && index < octets.count ? octets[index] : nil }
        self =
            switch (first(0), first(1), first(2), first(3)) {
            case (0, 0, 0xFE, 0xFF), (0, 0, 0, .some): .utf32(big: true)

            case (0xFF, 0xFE, 0, 0), (.some, 0, 0, 0): .utf32(big: false)

            case (0xFE, 0xFF, _, _), (0, .some, _, _): .utf16(big: true)

            case (0xFF, 0xFE, _, _), (.some, 0, _, _): .utf16(big: false)

            default: .utf8
            }
    }

    func width(_ scalar: Unicode.Scalar) -> UInt {
        switch self {
        case .utf8: UInt(scalar.utf8.count)

        case .utf16: scalar.value < 0x1_0000 ? 2 : 4

        case .utf32: 4
        }
    }

    func scalars(
        _ octets: some Swift::Collection<UInt8>
    ) throws(YAML.Parse.Error) -> [Unicode.Scalar] {
        switch self {
        case .utf8:
            try decode(octets, rest: 0, as: UTF8.self)

        case .utf16(let big):
            try decode(Self.units(Array(octets), width: 2, big: big), rest: octets.count % 2, as: UTF16.self)

        case .utf32(let big):
            try decode(Self.units(Array(octets), width: 4, big: big), rest: octets.count % 4, as: UTF32.self)
        }
    }

    private static func units<Unit: FixedWidthInteger>(
        _ octets: [UInt8],
        width: Int,
        big: Bool
    ) -> [Unit] {
        var units: [Unit] = []
        units.reserveCapacity(octets.count / width)
        var rest = octets[...]
        while rest.count >= width {
            let unit = rest.prefix(width)
            units.append(big ? joined(unit) : joined(unit.reversed()))
            rest = rest.dropFirst(width)
        }
        return units
    }

    private static func joined<Unit: FixedWidthInteger>(_ octets: some Swift::Sequence<UInt8>) -> Unit {
        octets.reduce(.zero) { $0 << 8 | Unit(truncatingIfNeeded: $1) }
    }

    private func decode<Form: Unicode.Encoding>(
        _ units: some Swift::Collection<Form.CodeUnit>,
        rest: Int,
        as form: Form.Type
    ) throws(YAML.Parse.Error) -> [Unicode.Scalar] {
        var scalars: [Unicode.Scalar] = []
        scalars.reserveCapacity(units.underestimatedCount)
        var iterator = units.makeIterator()
        var parser = Form.ForwardParser()
        while true {
            switch parser.parseScalar(from: &iterator) {
            case .valid(let encoded):
                scalars.append(Form.decode(encoded))

            case .emptyInput where rest == 0:
                return scalars

            case .emptyInput, .error:
                var cursor = YAML.Parse.Implementation.Cursor(self)
                while cursor.peek(in: scalars) != nil { cursor.advance(in: scalars) }
                throw .invalidEncoding(cursor.mark)
            }
        }
    }
}
