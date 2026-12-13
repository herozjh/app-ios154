import Foundation

/// iOS 15-compatible drop-in replacement for OSAllocatedUnfairLock.
/// Mirrors the API subset used by this project so call sites need no changes:
///   - init(initialState:)
///   - withLock { state in ... } -> R
///   - init()  (for Void state)
///   - lock() / unlock()  (for Void state)
final class CompatUnfairLock<State>: @unchecked Sendable {
    private let mutex = NSLock()
    private var value: State

    init(initialState: State) {
        self.value = initialState
    }

    func withLock<R>(_ body: (inout State) throws -> R) rethrows -> R {
        mutex.lock()
        defer { mutex.unlock() }
        return try body(&value)
    }
}

extension CompatUnfairLock where State == Void {
    convenience init() {
        self.init(initialState: ())
    }

    func lock() { mutex.lock() }
    func unlock() { mutex.unlock() }

    func withLock<R>(_ body: () throws -> R) rethrows -> R {
        mutex.lock()
        defer { mutex.unlock() }
        return try body()
    }
}
