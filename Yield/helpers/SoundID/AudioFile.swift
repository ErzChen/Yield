import AVFoundation

nonisolated func loadAudio32k(
    _ url: URL,
    maxSeconds: Double = 120
) throws -> [Float] {
    let file = try AVAudioFile(forReading: url)
    let rate = file.processingFormat.sampleRate
    let frames = AVAudioFrameCount(min(Double(file.length), rate * maxSeconds))
    
    guard
        let outputFormat = AVAudioFormat(
            standardFormatWithSampleRate: Spectrogram.sampleRate,
            channels: 1
        ),
        let input = AVAudioPCMBuffer(
            pcmFormat: file.processingFormat,
            frameCapacity: frames
        ),
        let converter = AVAudioConverter(
            from: file.processingFormat,
            to: outputFormat
        )
    else {
        throw SoundError.badAudio
    }
    
    try file.read(into: input, frameCount: frames)
    converter.sampleRateConverterAlgorithm = AVSampleRateConverterAlgorithm_Mastering
    converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue
    let capacity = AVAudioFrameCount(
        Double(input.frameLength) * Spectrogram.sampleRate / rate
    ) + 1024
    
    guard let output = AVAudioPCMBuffer(
        pcmFormat: outputFormat,
        frameCapacity: capacity
    ) else {
        throw SoundError.badAudio
    }
    
    nonisolated(unsafe) var given = false
    var error: NSError?
    
    converter.convert(to: output, error: &error) {
        _, status in
        
        if given {
            status.pointee = .endOfStream
            return nil
        }
        given = true
        status.pointee = .haveData
        return input
    }
    
    guard error == nil, let channel = output.floatChannelData else {
        throw SoundError.badAudio
    }
    
    return Array(UnsafeBufferPointer(start: channel[0], count: Int(output.frameLength)))
}

nonisolated func loadVideoAudio32k(
    _ url: URL,
    maxSeconds: Double = 120
) async throws -> [Float] {
    let asset = AVURLAsset(url: url)
    guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
        throw SoundError.noAudio
    }
    
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: Spectrogram.sampleRate,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 32,
        AVLinearPCMIsFloatKey: true,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false
    ])
    let provider = reader.outputProvider(for: output)
    try reader.start()
    
    let limit = Int(Spectrogram.sampleRate * maxSeconds)
    var samples: [Float] = []
    
    while samples.count < limit, let piece = try await provider.next() {
        let block = piece.withUnsafeSampleBuffer {
            sampleBuffer in CMSampleBufferGetDataBuffer(sampleBuffer)
        }
        
        guard let block else {
            continue
        }
        
        let count = CMBlockBufferGetDataLength(block) / MemoryLayout<Float>.stride
        var chunk = [Float](repeating: 0, count: count)
        CMBlockBufferCopyDataBytes(
            block,
            atOffset: 0,
            dataLength: count * MemoryLayout<Float>.stride,
            destination: &chunk
        )
        samples += chunk
    }
    
    if reader.status == .failed {
        throw reader.error ?? SoundError.badAudio
    }
    
    reader.cancelReading()
    return Array(samples.prefix(limit))
}
