import Tagged
extension YAML.Schema {
    @frozen
    public enum Identifier: Equatable, Hashable {
        case failsafe
        case json
        case core
    }
}
