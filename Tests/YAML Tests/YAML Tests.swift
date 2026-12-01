import Byte
import Testing
import YAML
import YAML_Standard

enum `YAML Tests` {}

extension `YAML Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}

        @Test func `parse keeps scalar resolution in compose`() throws {
            let stream = try YAML.Parse.events("[on, true, 42, \"42\"]")
            let graph = try YAML.Compose.graph(from: stream, schema: .core)
            guard case .sequence(let children) = graph[graph.root]?.kind else {
                Issue.record("Expected sequence root")
                return
            }
            #expect(graph[children[0]]?.tag == .string)
            #expect(graph[children[1]]?.tag == .boolean)
            #expect(graph[children[2]]?.tag == .integer)
            #expect(graph[children[3]]?.tag == .string)
        }

        @Test func `compose preserves alias identity and cycles`() throws {
            let stream = try YAML.Parse.events("&root [*root]")
            let graph = try YAML.Compose.graph(from: stream)
            guard case .sequence(let children) = graph[graph.root]?.kind else {
                Issue.record("Expected sequence root")
                return
            }
            #expect(children == [graph.root])
        }

        @Test func `byte input rejects malformed UTF 8`() {
            let bytes = [Byte(bitPattern: 0xC3), Byte(bitPattern: 0x28)]
            #expect(throws: YAML.Parse.Error.self) {
                _ = try YAML.Parse.events(bytes)
            }
        }

        @Test func `failsafe schema keeps plain scalars as strings`() throws {
            let stream = try YAML.Parse.events("true")
            let graph = try YAML.Compose.graph(from: stream, schema: .failsafe)
            #expect(graph[graph.root]?.tag == .string)
        }

        @Test func `parse rejects input with more events than the event limit`() throws {
            #expect(throws: YAML.Parse.Error.eventLimit) {
                _ = try YAML.Parse.events("[1, 2, 3]", limits: YAML.Limits(events: 8))
            }
            let stream = try YAML.Parse.events("[1, 2, 3]", limits: YAML.Limits(events: 9))
            #expect(stream.events.count == 9)
        }

        @Test func `core schema accepts only the YAML 1.2 spellings of null and booleans`() throws {
            let stream = try YAML.Parse.events("[tRUE, True, FALSE, nULL, Null, ~]")
            let graph = try YAML.Compose.graph(from: stream, schema: .core)
            guard case .sequence(let children) = graph[graph.root]?.kind else {
                Issue.record("Expected sequence root")
                return
            }
            #expect(graph[children[0]]?.tag == .string)
            #expect(graph[children[1]]?.tag == .boolean)
            #expect(graph[children[2]]?.tag == .boolean)
            #expect(graph[children[3]]?.tag == .string)
            #expect(graph[children[4]]?.tag == .null)
            #expect(graph[children[5]]?.tag == .null)
        }

        @Test func `json schema resolves only JSON spellings while core resolves more`() throws {
            let stream = try YAML.Parse.events("[True, ~, 0x1f, 0o17, +5, 012, .inf, 1.5e3]")
            let json = try YAML.Compose.graph(from: stream, schema: .json)
            let core = try YAML.Compose.graph(from: stream, schema: .core)
            guard case .sequence(let jsonChildren) = json[json.root]?.kind,
                case .sequence(let coreChildren) = core[core.root]?.kind
            else {
                Issue.record("Expected sequence roots")
                return
            }
            let jsonTags: [YAML.Tag?] = jsonChildren.map { json[$0]?.tag }
            let coreTags: [YAML.Tag?] = coreChildren.map { core[$0]?.tag }
            #expect(jsonTags == [.string, .string, .string, .string, .string, .string, .string, .floating])
            #expect(coreTags == [.boolean, .null, .integer, .integer, .integer, .integer, .floating, .floating])
            #expect(core[coreChildren[2]]?.kind == .scalar("31"))
            #expect(core[coreChildren[3]]?.kind == .scalar("15"))
        }
    }
}
