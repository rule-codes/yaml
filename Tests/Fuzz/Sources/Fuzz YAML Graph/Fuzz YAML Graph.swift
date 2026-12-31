import Byte
import Fuzz_Support
import Memory_Peak_Test_Support
import YAML

/// Reads the documents of a stream as graphs, within a fixed multiple of the input's size in memory. What was read is
/// written, in blocks and in flow, and reads back as the same graphs.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size).map(Byte.init(bitPattern:))
    let stream: YAML.Serialization.Stream
    do throws(YAML.Parse.Error) { stream = try YAML.Parse.events(bytes) } catch { return 0 }
    let graphs: [YAML.Representation.Graph]
    do throws(YAML.Compose.Error) {
        graphs = try Memory.Peak.within(Cardinal(UInt(16_384 + bytes.count * 1_024))) { () throws(YAML.Compose.Error) in
            try YAML.Compose.graphs(from: stream)
        }
    } catch {
        return 0
    }
    check(graphs, .default)
    check(graphs, YAML.Serialize.Options(collections: .flow))
    return 0
}

private func check(_ graphs: [YAML.Representation.Graph], _ options: YAML.Serialize.Options) {
    let written: String
    do {
        written = try YAML.Present.text(from: YAML.Serialize.stream(from: graphs, options: options))
    } catch {
        fatalError("graphs that were read are not written: \(error)")
    }
    do {
        let again = try YAML.Compose.graphs(from: YAML.Parse.events(written))
        require(again == graphs, "written graphs read as other graphs: \(String(reflecting: written))")
    } catch {
        fatalError("written graphs are refused: \(error) in \(String(reflecting: written))")
    }
}
