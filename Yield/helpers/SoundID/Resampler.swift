import AVFoundation

nonisolated final class Resampler: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat
    
    init(from inputFormat: AVAudioFormat) throws {
        guard
            let output = AVAudioFormat(
                standardFormatWithSampleRate: Spectrogram.sampleRate,
                channels: 1
            ),
            let converter = AVAudioConverter(
                from: inputFormat,
                to: output
            )
        else {
            throw SoundError.badAudio
        }
        self.outputFormat = output
        self.converter = converter
    }
    
    func convert(_ input: AVAudioPCMBuffer) -> [Float] {
        let size = AVAudioFrameCount(
            Double(input.frameLength) * Spectrogram.sampleRate / input.format.sampleRate
        ) + 32
        guard let output = AVAudioPCMBuffer(
            pcmFormat: outputFormat,
            frameCapacity: size
        ) else {
            return []
        }
        
        nonisolated(unsafe) var given = false
        var error: NSError?
        converter.convert(to: output, error: &error) {
            _, status in
            if given {
                status.pointee = .noDataNow
                return nil
            }
            
            given = true
            status.pointee = .haveData
            return input
        }
        
        guard
            error == nil,
            let channel = output.floatChannelData
        else {
            return []
        }
        
        return Array(
            UnsafeBufferPointer(
                start: channel[0],
                count: Int(output.frameLength)
            )
        )
    }
}
