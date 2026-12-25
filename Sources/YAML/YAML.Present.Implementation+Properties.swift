extension YAML.Present.Implementation {
    private typealias Reader = YAML.Parse.Implementation

    mutating func presentProperties(
        _ anchor: YAML.Serialization.Anchor?,
        _ tag: YAML.Tag
    ) throws(YAML.Present.Error) {
        if let anchor {
            guard Self.isWord(anchor.name),
                !Self.scalars(anchor.name).contains(where: Reader.isFlowIndicator)
            else { throw .invalidAnchor(anchor) }
            anchors.insert(anchor)
            writer.indicate("&" + anchor.name)
        }
        if let text = tag.text { writer.indicate(try shorthand(text, tag)) }
    }

    mutating func present(
        _ directives: [YAML.Presentation.Directive]
    ) throws(YAML.Present.Error) {
        handles = [:]
        for handle in ["!", "!!"] { handles[handle] = Reader.prefix(handle) }
        var declared: Set<String> = []
        for directive in directives {
            switch directive {
            case .version(let version):
                guard declared.insert("YAML").inserted else { throw .invalidDirective(directive) }
                writer.write("%YAML \(version.major).\(version.minor)")

            case .tag(let handle, let prefix):
                guard Self.isHandle(handle), !prefix.isEmpty, declared.insert(handle).inserted else {
                    throw .invalidDirective(directive)
                }
                handles[handle] = prefix
                writer.write(
                    "%TAG " + handle + " "
                        + Self.encoded(prefix.utf8.prefix(1)) { $0 == "!" || Reader.isTagCharacter($0) }
                        + Self.encoded(prefix.utf8.dropFirst(), Reader.isURI)
                )

            case .reserved(let name, let parameters):
                guard Self.isWord(name), name != "YAML", name != "TAG",
                    parameters.allSatisfy({ Self.isWord($0) && $0.utf8.first != UInt8(ascii: "#") })
                else { throw .invalidDirective(directive) }
                writer.write((["%" + name] + parameters).joined(separator: " "))
            }
            writer.breakLine()
        }
    }

    private func shorthand(_ text: String, _ tag: YAML.Tag) throws(YAML.Present.Error) -> String {
        let candidates = handles.filter { _, prefix in
            text.utf8.count > prefix.utf8.count && text.utf8.starts(with: prefix.utf8)
        }
        let best = candidates.max { left, right in
            (left.value.utf8.count, right.key) < (right.value.utf8.count, left.key)
        }
        if let best {
            let suffix = text.utf8.dropFirst(best.value.utf8.count)
            return best.key + Self.encoded(suffix, Reader.isTagCharacter)
        }
        guard Reader.isTag(text), Self.scalars(text).allSatisfy(Reader.isURI) else {
            throw .invalidTag(tag)
        }
        return "!<" + text + ">"
    }

    private static func isHandle(_ handle: String) -> Bool {
        if handle == "!" || handle == "!!" { return true }
        return handle.utf8.count > 2 && handle.hasPrefix("!") && handle.hasSuffix("!")
            && scalars(handle).dropFirst().dropLast().allSatisfy(Reader.isWord)
    }

    private static func isWord(_ text: String) -> Bool {
        !text.isEmpty
            && scalars(text).allSatisfy {
                Reader.isPrintable($0) && !Reader.isBlank($0) && !Reader.isBreak($0)
            }
    }

    private static func scalars(_ text: String) -> some Swift::Collection<Unicode.Scalar> {
        YAML.Present.Scalar.scalars(of: text)
    }

    private static func encoded(
        _ bytes: some Swift::Sequence<UInt8>,
        _ isAllowed: (Unicode.Scalar) -> Bool
    ) -> String {
        var output = ""
        for byte in bytes {
            let scalar = Unicode.Scalar(byte)
            if scalar != "%", isAllowed(scalar) {
                output.unicodeScalars.append(scalar)
            } else {
                output += (byte < 0x10 ? "%0" : "%") + String(byte, radix: 16, uppercase: true)
            }
        }
        return output
    }
}
