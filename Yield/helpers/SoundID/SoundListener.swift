import Observation
import Foundation

actor SoundIdentifier {
    let classes: [String]
    private let spectrogram: Spectrogram
    private let encoder: SoundEncoder
    private let head: SoundHead
    
    init() throws {
        spectrogram = try Spectrogram()
        encoder = try SoundEncoder()
        head = try SoundHead()
        classes = head.classes
    }
    
    func probabilities(_ window: [Float]) async throws -> [Float] {
        let spectrogramValues = try spectrogram.spectrogram(window)
        let fingerprint = try await encoder.embedding(spectrogramValues)
        return head.probabilities(fingerprint)
    }
}

@MainActor
@Observable
final class SoundListener {
    var status = "Tap the mic to listen"
    var matches: [SpeciesMatch] = []
    var levels: [Float] = []
    var isListening = false
    var startedAt: Date?
    var endedAt: Date?
    
    @ObservationIgnored private let mic = Microphone()
    @ObservationIgnored private var identifier: SoundIdentifier?
    
    func listen() async {
        guard !isListening else {
            return
        }
        
        isListening = true
        matches = []
        levels = []
        status = "Listening"
        startedAt = nil
        endedAt = nil
        
        defer {
            mic.stop()
            isListening = false
            if startedAt != nil && endedAt == nil {
                endedAt = .now
            }
        }
        
        do {
            let model = try identifier ?? SoundIdentifier()
            identifier = model
            var total = [Float](repeating: 0, count: model.classes.count)
            var heard = 0
            var used = 0
            
            let windows = try await mic.start {
                [weak self] new in
                
                Task {
                    @MainActor [weak self] in
                    
                    await self?.addLevels(new)
                }
            }
            startedAt = .now

            for await window in windows {
                let probs = try await model.probabilities(window)
                heard += 1

                
                let best = probs.indices.max { probs[$0] < probs[$1] } ?? 0
                if model.classes[best] != "background" {
                    for i in total.indices { total[i] += probs[i] }
                    used += 1
                }
            }

            if heard == 0 {
                status = "Too short. Try again"
            } else if used == 0 {
                status = "No animal detected"
            } else {
                await show(total.map { $0 / Float(used) }, model.classes)
            }
        } catch {
            print("Listen error:", error)
            status = "Couldn't listen"
        }
    }
    
    func stop() {
        if startedAt != nil && endedAt == nil {
            endedAt = .now
        }
        mic.stop()
    }
    
    private func addLevels(_ new: [Float]) async {
        for level in new {
            levels = Array((levels + [level]).suffix(50))
            try? await Task.sleep(for: .milliseconds(50))
        }
    }
    
    private func show(
        _ probs: [Float],
        _ classes: [String]
    ) async {
        let ranked = probs.indices.sorted { probs[$0] > probs[$1] }
        let best = ranked[0]
        
        if classes[best] == "background" {
            status = "No animal detected"
            return
        }
        
        if probs[best] < 0.3 {
            status = "Not sure. Try moving closer"
            return
        }
        
        let count = probs[best] >= 0.5 ? 1 : 3
        
        for index in ranked.filter({ classes[$0] != "background" }).prefix(count) {
            if let id = Int(classes[index]),
                let species = await SpeciesDatabase.shared.summary(id) {
                matches.append(
                    SpeciesMatch(
                        species: species,
                        confidence: probs[index]
                    )
                )
            }
        }
        
        status = matches.isEmpty
            ? "Not in the library"
            : (count == 1 ? "Heard" : "Possible matches")
    }
}
