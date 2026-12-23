extension YAML.Present {
    @frozen
    public enum Marker: Equatable, Hashable {
        case stated
        case always
    }
}
