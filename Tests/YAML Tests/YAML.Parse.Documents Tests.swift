import Byte
import Testing
import YAML

@Suite struct `YAML.Parse.Documents Tests` {
    private func contents(_ documents: inout YAML.Parse.Documents) throws -> [String]? {
        try documents.next()?.compactMap { event in
            if case .scalar(let content, _, _, _, _) = event { content } else { nil }
        }
    }

    @Test func `documents come one at a time and then nil`() throws {
        var documents = try YAML.Parse.Documents("a: 1\n---\nb\n...\n# note\n--- c\n")
        #expect(try contents(&documents) == ["a", "1"])
        #expect(try contents(&documents) == ["b"])
        #expect(try contents(&documents) == ["c"])
        #expect(try contents(&documents) == nil)
        #expect(try contents(&documents) == nil)
    }

    @Test(arguments: ["", "# note\n", "...\n"]) func `stream without a document gives nil`(_ source: String) throws {
        var documents = try YAML.Parse.Documents(source)
        #expect(try documents.next() == nil)
    }

    @Test func `events of all documents are those of the stream`() throws {
        let source = "%YAML 1.2\n---\n- &a x\n- *a\n...\n--- {b: c}\n---\n"
        var documents = try YAML.Parse.Documents(source)
        var events: [YAML.Serialization.Event] = []
        while let document = try documents.next() { events += document }
        #expect(events == Array(try YAML.Parse.events(source).events.dropFirst().dropLast()))
    }

    @Test func `fault is thrown at its own document and again after it`() throws {
        var documents = try YAML.Parse.Documents("- a\nb")
        #expect(try contents(&documents) == ["a"])
        #expect(documents.unfinished.isEmpty)
        let error = try #require(throws: YAML.Parse.Error.self) { try documents.next() }
        #expect(throws: error) { try documents.next() }
        #expect(throws: error) { try YAML.Parse.events("- a\nb") }
    }

    @Test func `events read before the fault stay to be seen`() throws {
        var documents = try YAML.Parse.Documents("--- x\n--- [a, {b: ]\n")
        #expect(try contents(&documents) == ["x"])
        #expect(throws: YAML.Parse.Error.self) { try documents.next() }
        let contents: [String] = documents.unfinished.compactMap { event in
            if case .scalar(let content, _, _, _, _) = event { content } else { nil }
        }
        #expect(contents == ["a", "b", ""])
    }

    @Test func `event limit holds for the whole stream`() throws {
        var documents = try YAML.Parse.Documents("a\n---\nb\n", limits: .init(events: 5))
        #expect(try contents(&documents) == ["a"])
        #expect(throws: YAML.Parse.Error.eventLimit) { try documents.next() }
    }

    @Test func `bytes are read in the encoding they show`() throws {
        var documents = try YAML.Parse.Documents([0xFE, 0xFF, 0, 0x61].map { Byte($0) })
        #expect(try contents(&documents) == ["a"])
    }
}
