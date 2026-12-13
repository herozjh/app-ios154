import Foundation

struct DownloadProgressSample: Sendable {
    var bytes: Int64
    var totalBytes: Int64
    var activeConnections: Int
    var generation: UInt64
    var timestamp: Date
}

struct DownloadProgressState: Sendable {
    var bytes: Int64 = 0
    var totalBytes: Int64 = 0
    var activeConnections: Int = 0
    var speed: Double = 0
    var generation: UInt64 = 0
    var lastBytes: Int64 = 0
    var lastTimestamp: Date?

    mutating func accumulate(_ sample: DownloadProgressSample) {
        if sample.generation != generation {
            generation = sample.generation
            speed = 0
            lastBytes = sample.bytes
            lastTimestamp = sample.timestamp
        } else if let lastTimestamp {
            let elapsed = sample.timestamp.timeIntervalSince(lastTimestamp)
            if elapsed > 0 {
                let instant = Double(sample.bytes - lastBytes) / elapsed
                speed = speed == 0 ? instant : instant * 0.25 + speed * 0.75
                lastBytes = sample.bytes
                self.lastTimestamp = sample.timestamp
            }
        } else {
            lastBytes = sample.bytes
            lastTimestamp = sample.timestamp
        }

        bytes = sample.bytes
        totalBytes = sample.totalBytes
        activeConnections = sample.activeConnections
    }

    func progress(downloadId: String) -> DownloadProgress {
        let fraction = totalBytes > 0 ? Double(bytes) / Double(totalBytes) : 0
        let remaining = speed > 0 && totalBytes > 0 ? Double(totalBytes - bytes) / speed : 0
        return DownloadProgress(
            downloadId: downloadId,
            bytesDownloaded: bytes,
            totalBytes: totalBytes,
            progress: fraction,
            speed: speed,
            remainingTime: remaining,
            status: .downloading,
            activeConnections: activeConnections
        )
    }
}

final class DownloadProgressPipeline: @unchecked Sendable {
    private let continuation: AsyncStream<DownloadProgressSample>.Continuation
    private let task: Task<Void, Never>
    private let lock = NSLock()
    private var generation: UInt64 = 0
    private var finished = false

    init(
        downloadId: String,
        intervalMilliseconds: Double = 100,
        handler: @escaping @Sendable (DownloadProgress) -> Void
    ) {
        let (stream, continuation) = AsyncStream<DownloadProgressSample>.makeStream(
            bufferingPolicy: .bufferingNewest(1)
        )
        self.continuation = continuation
        let interval = max(0.001, intervalMilliseconds) / 1000.0
        self.task = Task {
            var state = DownloadProgressState()
            var lastEmit = Date.distantPast
            for await sample in stream {
                state.accumulate(sample)
                let now = Date()
                let elapsed = now.timeIntervalSince(lastEmit)
                if elapsed >= interval {
                    handler(state.progress(downloadId: downloadId))
                    lastEmit = now
                }
            }
        }
    }

    var isFinished: Bool {
        lock.lock()
        defer { lock.unlock() }
        return finished
    }

    func send(bytes: Int64, totalBytes: Int64, activeConnections: Int) {
        guard !isFinished else { return }
        continuation.yield(
            DownloadProgressSample(
                bytes: bytes,
                totalBytes: totalBytes,
                activeConnections: activeConnections,
                generation: currentGeneration,
                timestamp: Date()
            )
        )
    }

    func reset() {
        lock.lock()
        generation &+= 1
        lock.unlock()
    }

    func complete() {
        lock.lock()
        let alreadyFinished = finished
        finished = true
        lock.unlock()
        guard !alreadyFinished else { return }
        continuation.finish()
    }

    func finish() {
        complete()
    }

    deinit {
        continuation.finish()
        task.cancel()
    }

    private var currentGeneration: UInt64 {
        lock.lock()
        defer { lock.unlock() }
        return generation
    }
}
