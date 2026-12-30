/// The bytes libFuzzer gives, as an array.
public func input(_ data: UnsafePointer<UInt8>?, _ size: Int) -> [UInt8] {
    guard let data = unsafe data else { return [] }
    return unsafe Array(UnsafeBufferPointer(start: data, count: size))
}
