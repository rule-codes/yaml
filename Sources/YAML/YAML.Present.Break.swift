extension YAML.Present {
    @frozen
    public enum Break: Equatable, Hashable {
        case lineFeed
        case carriageReturn
        case carriageReturnLineFeed
    }
}
