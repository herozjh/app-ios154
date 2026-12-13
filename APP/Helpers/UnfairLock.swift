import Foundation
import os

final class UnfairLock {
    private let storage = CompatUnfairLock()

    func lock() {
        storage.lock()
    }

    func unlock() {
        storage.unlock()
    }

    func withLock<R>(_ body: () throws -> R) rethrows -> R {
        storage.lock()
        defer { storage.unlock() }
        return try body()
    }
}