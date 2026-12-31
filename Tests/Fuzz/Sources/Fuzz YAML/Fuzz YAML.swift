import Byte
import Fuzz_Support
import Memory_Peak_Test_Support
import YAML

/// Reads a stream as events, within a fixed multiple of the input's size in memory, and one document at a time, which
/// gives the same events. What was read is written, plain and with other options, and reads back as the same events, which
/// stand for the same graphs.
@c(LLVMFuzzerTestOneInput)
public func fuzz(_ data: UnsafePointer<UInt8>?, _ size: Int) -> CInt {
    let bytes = unsafe input(data, size).map(Byte.init(bitPattern:))
    let limit = 16_384 + bytes.count * 1_024
    var whole: YAML.Serialization.Stream?
    var error: YAML.Parse.Error?
    do throws(YAML.Parse.Error) {
        whole = try Memory.Peak.within(Cardinal(UInt(limit))) { () throws(YAML.Parse.Error) in try YAML.Parse.events(bytes) }
    } catch let failure {
        error = failure
    }

    var events: [YAML.Serialization.Event] = []
    var stopped: YAML.Parse.Error?
    do throws(YAML.Parse.Error) {
        var documents = try YAML.Parse.Documents(bytes)
        while let document = try documents.next() { events += document }
    } catch let failure {
        stopped = failure
    }
    require(stopped == error, "a stream fails otherwise when it is read by document")
    guard let whole else { return 0 }
    // A document holds neither the start nor the end of its stream.
    require(events[...] == whole.events.dropFirst().dropLast(), "a stream read by document gives other events")

    check(whole, .default)
    check(whole, YAML.Present.Options(indentation: 1, width: 0, ending: .carriageReturnLineFeed))
    check(whole, YAML.Present.Options(indentation: 9, width: 12, ending: .carriageReturn))
    return 0
}

private func check(_ stream: YAML.Serialization.Stream, _ options: YAML.Present.Options) {
    let written: String
    do throws(YAML.Present.Error) {
        written = try YAML.Present.text(from: stream, options: options)
    } catch .undefinedAnchor {
        // Events hold an alias as it stands; that its anchor is there is known once a graph is made.
        return
    } catch {
        fatalError("a stream that was read is not written: \(error)")
    }
    do throws(YAML.Parse.Error) {
        let again = try YAML.Parse.events(written)
        let (first, second) = (unmarked(stream.events), unmarked(again.events))
        require(
            second == first,
            """
            a written stream reads as other events: \(String(reflecting: written)), \(first.count) and \(second.count), \
            first \(zip(first, second).first { $0 != $1 }.map(String.init(describing:)) ?? "at the end")
            """
        )
        require(graphs(again) == graphs(stream), "a written stream stands for other values: \(String(reflecting: written))")
    } catch {
        fatalError("a written stream is refused: \(error) in \(String(reflecting: written))")
    }
}

/// The graphs that a stream stands for, or why it stands for none.
private func graphs(
    _ stream: YAML.Serialization.Stream
) -> Result<[YAML.Representation.Graph], YAML.Compose.Error> {
    do throws(YAML.Compose.Error) {
        return .success(try YAML.Compose.graphs(from: stream))
    } catch {
        return .failure(error)
    }
}
