extension YAML {
    // UNFROZEN: local tags and the two non-specific tags, ! and ?, are still to be told apart.
    public enum Tag: Sendable, Equatable, Hashable {
        case nonSpecific
        case string
        case sequence
        case mapping
        case null
        case boolean
        case integer
        case floating
        case global(String)
    }
}
