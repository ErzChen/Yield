import AVFoundation

@MainActor
final class Microphone {
    private lazy var engine = AVAudioEngine()
    private var continuation: AsyncStream<[Float]>.Continuation?
    private var recent: RecentAudio?
    
    func start(
        onLevels: @escaping @Sendable ([Float]) -> Void
    ) async throws -> AsyncStream<[Float]> {
        guard await AVAudioApplication.requestRecordPermission() else {
            throw SoundError.badAudio
        }
        
        let session = AVAudioSession.sharedInstance()
        if session.category != .record {
            try session.setCategory(.record, mode: .measurement)
        }
        _ = try await session.activate()
        
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        let resampler = try Resampler(from: format)
        let recent = RecentAudio()
        self.recent = recent
        
        let (windows, continuation) = AsyncStream.makeStream(of: [Float].self)
        self.continuation = continuation
        
        try input.installAudioTap(
            onBus: 0,
            bufferSize: 4800,
            format: format
        ) {
            buffer, _ in
            let samples = resampler.convert(AVAudioPCMBuffer(copying: buffer))
            let levels = stride(from: 0, to: samples.count, by: 1600).map {
                start -> Float in
                
                let slice = samples[start..<min(start + 1600, samples.count)]
                let power = slice.reduce(0) { $0 + $1 * $1 } / Float(slice.count)
                let decibels = 10 * log10f(max(power, 1e-10))
                return min(max((decibels + 75) / 50, 0), 1)
            }
            onLevels(levels)
            if let window = recent.add(samples) {
                continuation.yield(window)
            }
        }
        
        try engine.start()
        return windows
    }
    
    func stop() {
        guard let continuation else {
            return
        }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        if let last = recent?.leftover() {
            continuation.yield(last)
        }
        continuation.finish()
        self.continuation = nil
        recent = nil
    }
}
