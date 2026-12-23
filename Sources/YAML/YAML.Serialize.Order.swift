extension YAML.Serialize {
    @frozen
    public enum Order: Equatable, Hashable {
        case graph
        case sorted
    }
}
