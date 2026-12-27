import Byte
import Lexer
import Testing
import Text
import YAML

extension `YAML.Parse Tests`.Test {
    @Suite struct Encoding {
        enum Form: CaseIterable {
            case utf8
            case utf16big
            case utf16little
            case utf32big
            case utf32little
        }

        static func bytes(_ text: String, _ form: Form) -> [Byte] {
            let octets: [UInt8] =
                switch form {
                case .utf8: Array(text.utf8)

                case .utf16big: text.utf16.flatMap { [UInt8($0 >> 8), UInt8($0 & 0xFF)] }

                case .utf16little: text.utf16.flatMap { [UInt8($0 & 0xFF), UInt8($0 >> 8)] }

                case .utf32big:
                    text.unicodeScalars.flatMap { scalar in
                        [24, 16, 8, 0].map { UInt8(scalar.value >> UInt32($0) & 0xFF) }
                    }

                case .utf32little:
                    text.unicodeScalars.flatMap { scalar in
                        [0, 8, 16, 24].map { UInt8(scalar.value >> UInt32($0) & 0xFF) }
                    }
                }
            return octets.map(Byte.init(bitPattern:))
        }

        static func failure(_ octets: [UInt8]) -> YAML.Parse.Error? {
            do throws(YAML.Parse.Error) {
                _ = try YAML.Parse.events(octets.map(Byte.init(bitPattern:)))
                return nil
            } catch {
                return error
            }
        }
    }
}

extension `YAML.Parse Tests`.Test.Encoding {
    @Test(arguments: Form.allCases)
    func `stream is read in each encoding, with and without a byte order mark`(_ form: Form) throws {
        let text = "a: é😀\n--- b\n"
        let expected = try Fixture.contents(YAML.Parse.events(text))
        #expect(expected == ["a", "é😀", "b"])
        #expect(try Fixture.contents(YAML.Parse.events(Self.bytes(text, form))) == expected)
        #expect(try Fixture.contents(YAML.Parse.events(Self.bytes("\u{FEFF}" + text, form))) == expected)
        #expect(try Fixture.contents(YAML.Parse.events(Self.bytes("a", form))) == ["a"])
        #expect(try Fixture.contents(YAML.Parse.events(Self.bytes("", form))) == [])
    }

    @Test(arguments: zip(Form.allCases, [7, 10, 10, 16, 16]))
    func `position counts lines, characters and the octets of the stream`(_ form: Form, offset: Int) {
        do throws(YAML.Parse.Error) {
            _ = try YAML.Parse.events(Self.bytes("- 😀\n@\n", form))
            Issue.record("Expected a failure")
        } catch {
            guard case .trailingContent(let position) = error else {
                Issue.record("Unexpected \(error)")
                return
            }
            #expect(String(describing: position.location) == "2:1")
            #expect(Int(bitPattern: position.offset) == offset)
        }
    }

    @Test func `offset counts two or four octets for a character of UTF-16`() {
        #expect(Self.offset("\u{FFFD}\n@") == 8)
        #expect(Self.offset("\u{10000}\n@") == 10)
    }

    private static func offset(_ text: String) -> Int? {
        do throws(YAML.Parse.Error) {
            _ = try YAML.Parse.events(Self.bytes("- " + text, .utf16big))
            return nil
        } catch {
            guard case .trailingContent(let position) = error else { return nil }
            return Int(bitPattern: position.offset)
        }
    }

    @Test func `octets that are no text of the encoding throw at their place`() {
        for octets: [UInt8] in [
            [0x61, 0x0A, 0x62, 0xFF],
            [0x61, 0, 0x0A, 0, 0x62, 0, 0x00, 0xD8],
            [0, 0x61, 0, 0x0A, 0, 0x62, 0xDC, 0x00],
            [0x61, 0, 0x0A, 0, 0x62, 0, 0x63],
            [0x61, 0, 0, 0, 0x0A, 0, 0, 0, 0x62, 0, 0, 0, 0, 0, 0x11, 0],
            [0, 0, 0, 0x61, 0, 0, 0, 0x0A, 0, 0, 0, 0x62, 0],
        ] {
            guard case .invalidEncoding(let position)? = Self.failure(octets) else {
                Issue.record("Expected an encoding failure for \(octets)")
                continue
            }
            #expect(String(describing: position.location) == "2:2")
        }
    }
}
