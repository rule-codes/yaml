#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Testing
    import YAML
    import YAML_YAML

    extension Allocations {
        static let document = "a"

        @Test
        func `parsing a document builds its stream of events`() {
            Self.record("YAML.Parse.events(_:limits:)", expected: 6) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.events(Self.document))
                } catch {}
            }
        }
    }
#endif
