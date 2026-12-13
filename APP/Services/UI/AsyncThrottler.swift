import Foundation

@MainActor
final class AsyncThrottler<Value: Sendable> {
    private let continuation: AsyncStream<Value>.Continuation
    private let task: Task<Void, Never>

    init(
        intervalMilliseconds: Double = 50,
        handler: @escaping @MainActor (Value) -> Void
    ) {
        let (stream, continuation) = AsyncStream<Value>.makeStream()
        self.continuation = continuation
        let interval = max(0.001, intervalMilliseconds) / 1000.0
        self.task = Task { @MainActor in
            var lastEmit = Date.distantPast
            for await value in stream {
                let now = Date()
                if now.timeIntervalSince(lastEmit) >= interval {
                    handler(value)
                    lastEmit = now
                }
            }
        }
    }

    func send(_ value: Value) {
        continuation.yield(value)
    }

    func cancel() {
        continuation.finish()
        task.cancel()
    }
}
