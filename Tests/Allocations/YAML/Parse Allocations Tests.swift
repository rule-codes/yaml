#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Testing
    import YAML

    extension Allocations {
        static let document = "a"

        @Test
        func `parsing a string builds its stream of events`() {
            Self.record("YAML.Parse.events(_: String, limits: YAML.Limits)", expected: 6) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.events(Self.document))
                } catch {}
            }
        }

        @Test
        func `parsing bytes builds its stream of events`() {
            let bytes: [Byte] = [Byte(bitPattern: 0x61)]
            Self.record("YAML.Parse.events(_: C, limits: YAML.Limits)", expected: 9) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.events(bytes))
                } catch {}
            }
        }
    }
#endif
