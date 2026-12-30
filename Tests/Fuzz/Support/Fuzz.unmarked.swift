import Lexer
import Text
public import YAML

/// The events of a stream without what writing it may change: the marks, the styles, whether a document's start and end
/// are stated, and whether text is marked as such by its tag or its quotes.
public func unmarked(_ events: [YAML.Serialization.Event]) -> [YAML.Serialization.Event] {
    let mark = Lexer.Position(offset: .init(0), location: .init(line: 1, column: 1))
    return events.map { event in
        switch event {
        case .streamStart: .streamStart(mark)
        case .streamEnd: .streamEnd(mark)

        case .documentStart(_, let directives, _):
            .documentStart(explicit: false, directives: directives, mark: mark)

        case .documentEnd: .documentEnd(explicit: false, mark: mark)

        case .scalar(let content, let anchor, let tag, _, _):
            // A plain scalar that is text may be written in quotes, which give it the tag of a string.
            .scalar(content: content, anchor: anchor, tag: tag == .string ? .nonSpecific : tag, style: .plain, mark: mark)

        case .sequenceStart(let anchor, let tag, _, _):
            .sequenceStart(anchor: anchor, tag: tag, style: .block, mark: mark)

        case .sequenceEnd: .sequenceEnd(mark)

        case .mappingStart(let anchor, let tag, _, _):
            .mappingStart(anchor: anchor, tag: tag, style: .block, mark: mark)

        case .mappingEnd: .mappingEnd(mark)
        case .alias(let anchor, _): .alias(anchor, mark)
        }
    }
}
