#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Testing
    import YAML

    extension Allocations {
        @Test
        func `presenting a stream builds its text`() {
            let stream: YAML.Serialization.Stream
            do throws(YAML.Parse.Error) { stream = try YAML.Parse.events("a") } catch { return }
            Self.record("YAML.Present.text(from:limits:options:)", expected: 3) {
                do throws(YAML.Present.Error) {
                    Benchmark.consume(try YAML.Present.text(from: stream))
                } catch {}
            }
        }

        @Test
        func `serializing a graph builds its events`() {
            let graph: YAML.Representation.Graph
            do { graph = try YAML.Compose.graph(from: YAML.Parse.events("a")) } catch { return }
            // CEILING: The result is a new array of events, which grows as the document's events are added.
            Self.record(
                "YAML.Serialize.stream(from: YAML.Representation.Graph, limits: YAML.Limits, options: Options)",
                expected: 6
            ) {
                do throws(YAML.Serialize.Error) {
                    Benchmark.consume(try YAML.Serialize.stream(from: graph))
                } catch {}
            }
        }

        @Test
        func `serializing graphs builds the events of each`() {
            let graphs: [YAML.Representation.Graph]
            do { graphs = try YAML.Compose.graphs(from: YAML.Parse.events("a")) } catch { return }
            // CEILING: The result is a new array of events, which grows as each document's events are added.
            Self.record(
                "YAML.Serialize.stream(from: [YAML.Representation.Graph], limits: YAML.Limits, options: Options)",
                expected: 6
            ) {
                do throws(YAML.Serialize.Error) {
                    Benchmark.consume(try YAML.Serialize.stream(from: graphs))
                } catch {}
            }
        }
    }
#endif
