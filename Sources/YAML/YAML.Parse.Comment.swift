extension YAML.Parse {
    @frozen
    public enum Comment: Equatable, Hashable {
        case separated
        case adjacent
    }
}
