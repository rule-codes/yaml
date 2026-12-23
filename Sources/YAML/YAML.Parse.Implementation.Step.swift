extension YAML.Parse.Implementation {
    enum Step {
        case block(Block)
        case blockEnd(Block, Candidate)
        case sequenceEntry(indent: Int, depth: Int)
        case sequenceNext(indent: Int, depth: Int)
        case mappingEntry(indent: Int, depth: Int)
        case mappingKeyEnd(Candidate, indent: Int, depth: Int)
        case mappingValue(indent: Int, depth: Int)
        case mappingNext(indent: Int, depth: Int)
        case content(Properties, depth: Int)
        case flowNode(depth: Int, optional: Bool)
        case flowItem(depth: Int)
        case flowItemEnd(Candidate, depth: Int)
        case flowPairValue(depth: Int)
        case flowPairEnd(depth: Int)
        case flowSequenceNext(depth: Int)
        case flowEntry(depth: Int)
        case flowEntryValue(depth: Int)
        case flowMappingNext(depth: Int)
    }
}
