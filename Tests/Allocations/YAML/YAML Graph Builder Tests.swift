#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Testing
    import YAML

    extension Allocations {
        @Test
        func `The first reserved node grows the builder's array once`() {
            Self.record("YAML.Representation.Graph.Builder.reserve()", expected: 1) {
                var builder = YAML.Representation.Graph.Builder()
                Benchmark.consume(builder.reserve())
            }
        }

        @Test
        func `Builder.define(_:as:) stores a node`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            let node = YAML.Representation.Node(tag: .string, kind: .scalar("a"))
            Self.record("YAML.Representation.Graph.Builder.define(_:as:)", expected: 3) {
                do throws(YAML.Representation.Graph.Error) {
                    try builder.define(identifier, as: node)
                } catch {}
            }
        }

        @Test
        func `Builder.finalize(root:) builds a graph`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            do throws(YAML.Representation.Graph.Error) {
                try builder.define(
                    identifier,
                    as: YAML.Representation.Node(tag: .string, kind: .scalar("a"))
                )
            } catch { return }
            Self.record("YAML.Representation.Graph.Builder.finalize(root:)", expected: 5) {
                do throws(YAML.Representation.Graph.Error) {
                    Benchmark.consume(try builder.finalize(root: identifier))
                } catch {}
            }
        }

        @Test
        func `Graph.init(root:nodes:) keeps its nodes`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            let nodes = [YAML.Representation.Node(tag: .string, kind: .scalar("a"))]
            Self.record("YAML.Representation.Graph.init(root:nodes:)", expected: 4) {
                do throws(YAML.Representation.Graph.Error) {
                    Benchmark.consume(
                        try YAML.Representation.Graph(root: identifier, nodes: nodes)
                    )
                } catch {}
            }
        }

        @Test
        func `Graph.subscript(_:) reads a node`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            do throws(YAML.Representation.Graph.Error) {
                try builder.define(
                    identifier,
                    as: YAML.Representation.Node(tag: .string, kind: .scalar("a"))
                )
                let graph = try builder.finalize(root: identifier)
                Self.record("YAML.Representation.Graph.subscript(_:)", expected: 0) {
                    Benchmark.consume(graph[identifier])
                }
            } catch {}
        }

        @Test
        func `Graph.== compares two graphs`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            let nodes = [YAML.Representation.Node(tag: .string, kind: .scalar("a"))]
            do throws(YAML.Representation.Graph.Error) {
                let graph = try YAML.Representation.Graph(root: identifier, nodes: nodes)
                Self.record("YAML.Representation.Graph.==(_:_:)", expected: 1) {
                    Benchmark.consume(graph == graph)
                }
            } catch {}
        }

        @Test
        func `Graph.hash(into:) hashes the root`() {
            var builder = YAML.Representation.Graph.Builder()
            let identifier = builder.reserve()
            let nodes = [YAML.Representation.Node(tag: .string, kind: .scalar("a"))]
            do throws(YAML.Representation.Graph.Error) {
                let graph = try YAML.Representation.Graph(root: identifier, nodes: nodes)
                var hasher = Hasher()
                Self.record("YAML.Representation.Graph.hash(into:)", expected: 0) {
                    graph.hash(into: &hasher)
                }
                Benchmark.consume(hasher.finalize())
            } catch {}
        }

        @Test
        func `Mapping.Entry.init(key:value:) pairs two identifiers`() {
            var builder = YAML.Representation.Graph.Builder()
            let key = builder.reserve()
            let value = builder.reserve()
            Self.record("YAML.Representation.Mapping.Entry.init(key:value:)", expected: 0) {
                Benchmark.consume(YAML.Representation.Mapping.Entry(key: key, value: value))
            }
        }

        @Test
        func `Serialization.Stream.init(events:) keeps its events`() {
            let events: [YAML.Serialization.Event] = []
            Self.record("YAML.Serialization.Stream.init(events:)", expected: 0) {
                Benchmark.consume(YAML.Serialization.Stream(events: events))
            }
        }

        @Test
        func `Compose.graph(from:schema:limits:) composes a stream`() {
            let stream: YAML.Serialization.Stream
            do throws(YAML.Parse.Error) { stream = try YAML.Parse.events("a") } catch { return }
            // CEILING: The documents, the builder's nodes and origins, the finished nodes and the graph's storage are each kept in a buffer of their own.
            Self.record("YAML.Compose.graph(from:schema:limits:)", expected: 8) {
                do throws(YAML.Compose.Error) {
                    Benchmark.consume(try YAML.Compose.graph(from: stream))
                } catch {}
            }
        }
    }
#endif
