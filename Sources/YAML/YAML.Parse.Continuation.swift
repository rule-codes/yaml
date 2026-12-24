extension YAML.Parse {
    @frozen
    public enum Continuation: Equatable, Hashable {
        case indented
        case anywhere
    }
}
