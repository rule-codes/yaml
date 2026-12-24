extension YAML.Parse {
    @frozen
    public enum Verbatim: Equatable, Hashable {
        case tag
        case text
    }
}
