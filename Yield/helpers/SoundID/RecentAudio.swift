import Foundation

nonisolated final class RecentAudio: @unchecked Sendable {
    private let lock = NSLock()
    private var samples: [Float] = []
    private var newSamples = 0

    func add(_ chunk: [Float]) -> [Float]? {
        lock.lock()
        defer { lock.unlock() }

        samples += chunk
        newSamples += chunk.count
        let extra = samples.count - Spectrogram.windowSamples
        if extra > 0 { samples.removeFirst(extra) }

        guard samples.count == Spectrogram.windowSamples, newSamples >= 80_000 else {
            return nil
        }
        newSamples = 0
        return samples
    }

    func leftover() -> [Float]? {
        lock.lock()
        defer { lock.unlock() }

        guard newSamples >= 32_000 else { return nil }
        newSamples = 0
        return samples
    }
}
