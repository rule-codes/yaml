extension YAML.Presentation {
    @frozen
    public enum Directive: Equatable, Hashable {
        case version(YAML.Version)
        case tag(handle: String, prefix: String)
        case reserved(name: String, parameters: [String])
    }
}
