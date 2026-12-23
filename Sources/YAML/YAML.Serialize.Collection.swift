extension YAML.Serialize {
    @frozen
    public enum Collection: Equatable, Hashable {
        case block
        case flow
    }
}
