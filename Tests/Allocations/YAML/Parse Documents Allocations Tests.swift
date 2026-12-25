#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Testing
    import YAML

    extension Allocations {
        @Test
        func `reading the documents of a string keeps its scalars`() {
            // CEILING: The parser keeps the text's scalars for the documents it reads later.
            Self.record("YAML.Parse.Documents.init(_: String, limits: YAML.Limits, options: YAML.Parse.Options)", expected: 1) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.Documents("a"))
                } catch {}
            }
        }

        @Test
        func `reading the documents of bytes keeps their scalars`() {
            let bytes: [Byte] = [Byte(bitPattern: 0x61)]
            // CEILING: The bytes are copied once into an array, and the parser keeps their scalars.
            Self.record("YAML.Parse.Documents.init(_: C, limits: YAML.Limits, options: YAML.Parse.Options)", expected: 2) {
                do throws(YAML.Parse.Error) {
                    Benchmark.consume(try YAML.Parse.Documents(bytes))
                } catch {}
            }
        }
    }
#endif
