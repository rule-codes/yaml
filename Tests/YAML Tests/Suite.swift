import Testing

enum Suite {}

extension Suite {
    struct Case: Sendable {
        let id: String
        let name: String
        let source: String
        let events: String?
    }
}

extension Suite.Case: CustomTestStringConvertible {
    var testDescription: String { id + " " + name }
}
