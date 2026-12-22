extension YAML.Presentation {
    @frozen
    public enum Style: Equatable, Hashable {
        case plain
        case singleQuoted
        case doubleQuoted
        case literal
        case folded
        case block
        case flow
    }
}
