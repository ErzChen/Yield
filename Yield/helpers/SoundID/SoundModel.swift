import CoreML
import Accelerate

nonisolated struct SoundHead {
    static let embeddingSize = 1536

    let classes: [String]
    private let weight: [Float]
    private let bias: [Float]
    private let mean: [Float]
    private let std: [Float]

    init() throws {
        guard let url = Bundle.main.url(forResource: "classes", withExtension: "json") else {
            throw SoundError.missingResource("classes.json")
        }
        classes = try JSONDecoder().decode([String].self, from: Data(contentsOf: url))
        let size = Self.embeddingSize
        weight = try loadFloats("head_weight_489x1536", count: classes.count * size)
        bias = try loadFloats("head_bias_489", count: classes.count)
        mean = try loadFloats("head_mean_1536", count: size)
        std = try loadFloats("head_std_1536", count: size)
    }

    func probabilities(_ embedding: [Float]) -> [Float] {
        precondition(embedding.count == Self.embeddingSize)
        let zScores = (0..<Self.embeddingSize).map { (embedding[$0] - mean[$0]) / std[$0] }

        var logits = [Float](repeating: 0, count: classes.count)
        vDSP_mmul(
            weight, 1,
            zScores, 1,
            &logits, 1,
            vDSP_Length(classes.count),
            1,
            vDSP_Length(Self.embeddingSize)
        )
        for i in logits.indices {
            logits[i] += bias[i]
        }

        let top = logits.max() ?? 0
        let exponents = logits.map { expf($0 - top) }
        let total = exponents.reduce(0, +)
        return exponents.map { $0 / total }
    }
}

actor SoundEncoder {
    private let model: MLModel

    init() throws {
        guard let url = Bundle.main.url(forResource: "AudioEncoder", withExtension: "mlmodelc") else {
            throw SoundError.missingResource("AudioEncoder.mlmodelc")
        }
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        model = try MLModel(contentsOf: url, configuration: configuration)
    }

    func embedding(_ spectrogram: [Float]) throws -> [Float] {
        let input = MLMultiArray(MLShapedArray<Float>(scalars: spectrogram, shape: [1, 500, 128]))
        let features = try MLDictionaryFeatureProvider(
            dictionary: ["spectrogram": MLFeatureValue(multiArray: input)]
        )
        let result = try model.prediction(from: features)
        guard let output = result.featureValue(for: "embedding")?.multiArrayValue else {
            throw SoundError.badAudio
        }
        return MLShapedArray<Float>(converting: output).scalars
    }
}
