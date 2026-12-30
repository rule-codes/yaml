import Synchronization

@_extern(c, "__sanitizer_install_malloc_and_free_hooks")
private func install(
    _ allocated: @convention(c) (UnsafeRawPointer?, Int) -> Void,
    _ freed: @convention(c) (UnsafeRawPointer?) -> Void
) -> CInt

@_extern(c, "__sanitizer_get_allocated_size")
private func size(_ pointer: UnsafeRawPointer?) -> Int

/// The memory a call holds at once, counted by the address sanitizer's allocator.
public enum Memory {

    private static let held = Atomic<Int>(0)

    private static let highest = Atomic<Int>(0)

    private static let isCounted: Bool = unsafe install(
        { _, size in
            let now = Memory.held.add(size, ordering: .relaxed).newValue
            Memory.highest.max(now, ordering: .relaxed)
        },
        { pointer in
            Memory.held.subtract(unsafe size(pointer), ordering: .relaxed)
        }
    ) != 0

    /// Runs `body` and traps where it holds more than `limit` bytes at once on top of what was held before.
    public static func within<Value, Failure>(
        _ limit: Int,
        _ body: () throws(Failure) -> Value
    ) throws(Failure) -> Value {
        require(isCounted, "the address sanitizer counts no memory")
        let before = held.load(ordering: .relaxed)
        highest.store(before, ordering: .relaxed)
        defer {
            let most = highest.load(ordering: .relaxed) - before
            require(most <= limit, "\(most) bytes were held at once, more than \(limit)")
        }
        return try body()
    }
}
