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
    }
#endif
