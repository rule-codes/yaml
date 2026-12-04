internal import Lexer
internal import YAML_Org_YAML

extension YAML.Parse.Implementation {
    /// A step of the block and flow grammar.
    ///
    /// A nested node is parsed from a stack of steps kept on the heap, not by recursion on the
    /// call stack, so how deep the input may nest is bounded by `YAML.Limits.depth` alone and
    /// not by the stack of the thread that parses.
    enum Step {
        case blockNode(parent: Int, depth: Int, collections: Bool, compact: Bool)
        case blockNodeEnd(Node)
        case blockContent(parent: Int, depth: Int, compact: Bool)
        case blockValue(indent: Int, depth: Int)
        case blockSequence(indent: Int, depth: Int)
        case blockEntry(indent: Int, depth: Int)
        case blockEntryEnd(indent: Int, depth: Int)
        case blockMapping(indent: Int, depth: Int)
        case blockPair(indent: Int, depth: Int)
        case blockPairEnd(indent: Int, depth: Int)
        case blockKeyEnd(indent: Int, depth: Int, line: Int)
        case anchor(YAML.Serialization.Anchor, index: Int, start: Lexer.Position)
        case inline(parent: Int, depth: Int)
        case inlineContent(parent: Int, depth: Int)
        case flowNode(depth: Int)
        case flowNodeEnd
        case flowValue(depth: Int, closing: Character)
        case flowSequence(depth: Int)
        case flowItem(depth: Int)
        case flowItemEnd(depth: Int, index: Int, start: Lexer.Position, line: Int)
        case flowPairEnd(depth: Int)
        case flowSequenceNext(depth: Int)
        case flowMapping(depth: Int)
        case flowEntry(depth: Int)
        case flowEntryValue(depth: Int)
        case flowMappingNext(depth: Int)
    }
}
