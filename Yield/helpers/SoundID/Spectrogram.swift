import AVFoundation
import Accelerate

enum SoundError: Error {
    case missingResource(String)
    case badAudio
    case noAudio    
}

nonisolated func loadFloats(_ name: String, count: Int) throws -> [Float] {
    guard let url = Bundle.main.url(forResource: name, withExtension: "f32") else {
        throw SoundError.missingResource(name)
    }
    let data = try Data(contentsOf: url)
    guard data.count == count * MemoryLayout<Float>.stride else {
        throw SoundError.missingResource("\(name) has the wrong size")
    }
    return data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
}

nonisolated struct Spectrogram {
    static let sampleRate = 32_000.0
    static let windowSamples = 160_000

    private let frameLength = 640
    private let hop = 320
    private let fftSize = 1024
    private let bins = 513
    private let frames = 500
    private let melBands = 128

    private let hann: [Float]
    private let melMatrix: [Float]

    init() throws {
        hann = try loadFloats("hann_window_640", count: 640)
        melMatrix = try loadFloats("mel_matrix_513x128", count: 513 * 128)
    }

    func spectrogram(_ samples: [Float]) throws -> [Float] {
        guard
            let dft = vDSP_DFT_zop_CreateSetup(
                nil,
                vDSP_Length(fftSize),
                .FORWARD
            )
        else {
            throw SoundError.badAudio
        }
        defer { vDSP_DFT_DestroySetup(dft) }

        var window = Array(samples.prefix(Self.windowSamples))
        window += [Float](repeating: 0, count: Self.windowSamples - window.count)
        let edge = [Float](repeating: 0, count: hop / 2)
        let padded = edge + window + edge

        var magnitudes = [Float](repeating: 0, count: frames * bins)
        var inReal = [Float](repeating: 0, count: fftSize)
        let inImag = [Float](repeating: 0, count: fftSize)
        var outReal = [Float](repeating: 0, count: fftSize)
        var outImag = [Float](repeating: 0, count: fftSize)

        for frame in 0..<frames {
            let start = frame * hop
            for i in 0..<frameLength {
                inReal[i] = padded[start + i] * hann[i]
            }
            vDSP_DFT_Execute(dft, inReal, inImag, &outReal, &outImag)
            for bin in 0..<bins {
                magnitudes[frame * bins + bin] = hypotf(outReal[bin], outImag[bin])
            }
        }

        var mel = [Float](repeating: 0, count: frames * melBands)
        vDSP_mmul(
            magnitudes, 1,
            melMatrix, 1,
            &mel, 1,
            vDSP_Length(frames),
            vDSP_Length(melBands),
            vDSP_Length(bins)
        )

        return mel.map { 0.1 * logf(max($0, 1e-5)) }
    }
}
