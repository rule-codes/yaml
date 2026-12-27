extension YAML.Parse.Implementation {
    enum Step {
        case block(Block)
        case blockEnd(Block, Candidate)
        case sequenceEntry(indent: Int, depth: UInt)
        case sequenceNext(indent: Int, depth: UInt)
        case mappingEntry(indent: Int, depth: UInt)
        case mappingKeyEnd(Candidate, indent: Int, depth: UInt)
        case mappingValue(indent: Int, depth: UInt)
        case mappingNext(indent: Int, depth: UInt)
        case content(Properties, depth: UInt)
        case flow(Flow)
    }
}
