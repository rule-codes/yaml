#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Testing
    import YAML

    extension Allocations {
        static let document = "a"

        @Test
        func `parsing a string builds its stream of events`() {
            // CEILING: The parser keeps the text's scalars and the result is a new array of events.
            Self.record("YAML.Parse.events(_: String, limits: YAML.Limits, options: Options)", expected: 4) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.events(Self.document))
                } catch {}
            }
        }

        @Test
        func `parsing bytes builds its stream of events`() {
            let bytes: [Byte] = [Byte(bitPattern: 0x61)]
            // CEILING: The bytes are copied once into an array, the parser keeps their scalars and the result is a new array of events.
            Self.record("YAML.Parse.events(_: C, limits: YAML.Limits, options: Options)", expected: 5) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.events(bytes))
                } catch {}
            }
        }
    }
#endif
