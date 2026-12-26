import CoreML
import Vision
import UIKit

struct SpeciesMatch: Identifiable, Hashable {
    let species: SpeciesSummary
    let confidence: Float

    var id: Int { species.id }
}

struct IdentifyResult: Hashable {
    let matches: [SpeciesMatch]
    let photoCount: Int
}

enum ClassifierError: Error {
    case modelMissing
    case badImage
}

actor SpeciesClassifier {
    static let shared = SpeciesClassifier()

    private let otherLabel = "other"
    private var model: VNCoreMLModel?
    
    func warmUp() {
        _ = try? loadModel()
    }

    func identify(
        _ images: [UIImage],
    ) async throws -> IdentifyResult {
        var vectors: [[String: Float]] = []
        for image in images {
            vectors.append(try probabilities(for: image))
        }

        guard !vectors.isEmpty else {
            return IdentifyResult(matches: [], photoCount: 0)
        }

        let combined = combine(vectors)
        let matches = await matches(from: combined)
        return IdentifyResult(matches: matches, photoCount: vectors.count)
    }

    private func loadModel() throws -> VNCoreMLModel {
        if let model {
            return model
        }

        guard let url = Bundle.main.url(forResource: "YieldID", withExtension: "mlmodelc") else {
            throw ClassifierError.modelMissing
        }

        let configuration = MLModelConfiguration()
        configuration.computeUnits = .all
        let loaded = try VNCoreMLModel(for: MLModel(contentsOf: url, configuration: configuration))
        model = loaded
        return loaded
    }

    private func probabilities(for image: UIImage) throws -> [String: Float] {
        guard let data = image.jpegData(compressionQuality: 0.95) else {
            throw ClassifierError.badImage
        }

        let request = VNCoreMLRequest(model: try loadModel())
        request.imageCropAndScaleOption = .centerCrop
        try VNImageRequestHandler(data: data).perform([request])

        let observations = request.results as? [VNClassificationObservation] ?? []
        return Dictionary(
            observations.map { ($0.identifier, $0.confidence) },
            uniquingKeysWith: {
                first, _ in

                first
            }
        )
    }

    private func combine(
        _ vectors: [[String: Float]]
    ) -> [String: Float] {
        guard let first = vectors.first else {
            return [:]
        }

        let count = Float(vectors.count)
        var combined: [String: Float] = [:]

        for label in first.keys {
            let sum = vectors.reduce(0) { $0 + ($1[label] ?? 0) }
            combined[label] = sum / count
        }

        let total = combined.values.reduce(0, +)
        guard total > 0 else {
            return combined
        }
        return combined.mapValues { $0 / total }
    }

    private func matches(from probabilities: [String: Float]) async -> [SpeciesMatch] {
        let ranked = probabilities.sorted {
            first, second in

            first.value > second.value
        }

        guard
            let top = ranked.first,
            top.key != otherLabel,
            top.value >= IDSettings.cutoff
        else {
            return []
        }

        var matches: [SpeciesMatch] = []
        let limit = IDSettings.isStrict ? 1 : 3
        
        for (label, confidence) in ranked {
            guard matches.count < limit else {
                break
            }
            guard
                let id = Int(label),
                let species = await SpeciesDatabase.shared.summary(id)
            else {
                continue
            }
            matches.append(SpeciesMatch(species: species, confidence: confidence))
        }
        return matches
    }
}
