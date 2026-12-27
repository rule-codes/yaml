extension YAML.Parse.Implementation {
    enum Flow {
        case node(depth: UInt, optional: Bool)
        case item(depth: UInt)
        case itemEnd(Candidate, depth: UInt)
        case pairValue(depth: UInt)
        case pairEnd(depth: UInt)
        case sequenceNext(depth: UInt)
        case entry(depth: UInt)
        case entryValue(depth: UInt)
        case mappingNext(depth: UInt)
    }
}
