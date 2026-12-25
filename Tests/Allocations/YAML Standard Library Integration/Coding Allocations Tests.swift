#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Testing
    import YAML
    import YAML_Standard_Library_Integration

    extension Allocations {
        @Test
        func `describing a location builds its text`() {
            let location = YAML.Source.Location(line: 1, column: 1)
            // CEILING: The text is longer than a small string; the interpolation reserves from its literal parts and grows as the numbers are added.
            Self.record("YAML.Source.Location.description", expected: 2) {
                Benchmark.consume(location.description)
            }
        }

        @Test
        func `decoding a string builds its value`() {
            // CEILING: The text is parsed into events and composed into a graph, and the Decodable protocol boxes the decoder.
            Self.record(
                "YAML.decode(_: T.Type, from: String, schema: YAML.Compose.Schema, limits: YAML.Limits, userInfo: [CodingUserInfoKey: some Sendable])",
                expected: 14
            ) {
                do throws(DecodingError) {
                    Benchmark.consume(try YAML.decode(Int.self, from: "1"))
                } catch {}
            }
        }

        @Test
        func `decoding bytes builds their value`() {
            let bytes: [Byte] = [Byte(bitPattern: 0x31)]
            // CEILING: The text is parsed into events and composed into a graph, and the Decodable protocol boxes the decoder.
            Self.record(
                "YAML.decode(_: T.Type, from: Bytes, schema: YAML.Compose.Schema, limits: YAML.Limits, userInfo: [CodingUserInfoKey: some Sendable])",
                expected: 15
            ) {
                do throws(DecodingError) {
                    Benchmark.consume(try YAML.decode(Int.self, from: bytes))
                } catch {}
            }
        }

        @Test
        func `decoding the documents of a string builds their values`() {
            // CEILING: The text is parsed into events and composed into graphs, each value is read through a boxed decoder, and the result is an array.
            Self.record(
                "YAML.decode(documents: T.Type, from: String, schema: YAML.Compose.Schema, limits: YAML.Limits, userInfo: [CodingUserInfoKey: some Sendable])",
                expected: 17
            ) {
                do throws(DecodingError) {
                    Benchmark.consume(try YAML.decode(documents: Int.self, from: "1"))
                } catch {}
            }
        }

        @Test
        func `decoding the documents of bytes builds their values`() {
            let bytes: [Byte] = [Byte(bitPattern: 0x31)]
            // CEILING: The text is parsed into events and composed into graphs, each value is read through a boxed decoder, and the result is an array.
            Self.record(
                "YAML.decode(documents: T.Type, from: Bytes, schema: YAML.Compose.Schema, limits: YAML.Limits, userInfo: [CodingUserInfoKey: some Sendable])",
                expected: 18
            ) {
                do throws(DecodingError) {
                    Benchmark.consume(try YAML.decode(documents: Int.self, from: bytes))
                } catch {}
            }
        }

        @Test
        func `encoding a value builds its text`() {
            // CEILING: The value becomes a tree, a graph and events before the text is written.
            Self.record("YAML.encode(_:limits:userInfo:dump:)", expected: 14) {
                do throws(EncodingError) {
                    Benchmark.consume(try YAML.encode(1))
                } catch {}
            }
        }

        @Test
        func `encoding values builds one document for each`() {
            let values = [1, 2, 3]
            // CEILING: Each of the three values becomes a tree, a graph and events before the text of its document is written.
            Self.record("YAML.encode(documents:limits:userInfo:dump:)", expected: 44) {
                do throws(EncodingError) {
                    Benchmark.consume(try YAML.encode(documents: values))
                } catch {}
            }
        }
    }
#endif
