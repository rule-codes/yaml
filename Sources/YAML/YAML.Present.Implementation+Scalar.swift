extension YAML.Present.Implementation {
    mutating func presentScalar(
        _ content: String,
        anchor: YAML.Serialization.Anchor?,
        tag: YAML.Tag,
        style: YAML.Presentation.Style,
        _ place: Place
    ) throws(YAML.Present.Error) {
        guard style != .block, style != .flow else { throw .invalidStyle(style, index: position) }
        let scalar = YAML.Present.Scalar(content)
        let chosen = scalar.style(style, isFlow: place.isFlow, isKey: place.isKey)
        try presentProperties(anchor, tag == .string && chosen != .plain ? .nonSpecific : tag)
        let indent = indentation(in: place, by: indentation)
        switch chosen {
        case .plain where content.isEmpty:
            guard !place.isItem || anchor != nil || tag != .nonSpecific else {
                throw .emptyNode(index: position)
            }

        case .literal, .folded:
            writer.write(scalar, isFolded: chosen == .folded, indent: indent, hint: options.indentation)

        case .singleQuoted:
            writer.write("'")
            writer.write(scalar, at: indent) { $0 == "'" ? "''" : nil }
            writer.write("'")

        case .doubleQuoted:
            writer.write("\"")
            writer.write(scalar, at: indent, escape: YAML.Present.Scalar.escape)
            writer.write("\"")

        default:
            writer.write(scalar, at: indent) { _ in nil }
        }
    }
}
