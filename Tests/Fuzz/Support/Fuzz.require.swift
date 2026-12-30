/// Traps with a message where a promise is broken. An optimized build traps without the message of `precondition`.
public func require(_ isKept: Bool, _ message: @autoclosure () -> String) {
    if !isKept { fatalError(message()) }
}
