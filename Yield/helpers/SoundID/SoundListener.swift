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

struct Tally {
    var total: [Float]
    var heard = 0
    var used = 0
    
    init(classCount: Int) {
        total = [Float](repeating: 0, count: classCount)
    }
    
    mutating func add(_ probs: [Float], classes: [String]) {
        heard += 1
        let best = probs.indices.max { probs[$0] < probs[$1] } ?? 0
        
        guard classes[best] != "background" else {
            return
        }
        
        for i in total.indices {
            total[i] += probs[i]
        }
        used += 1
    }
    
    var average: [Float] {
        total.map { $0 / Float(max(used, 1)) }
    }
}

@MainActor
@Observable
final class SoundListener {
    var status = "Tap the mic to listen"
    var matches: [SpeciesMatch] = []
    var levels: [Float] = []
    var isListening = false
    var isAnalyzing = false
    var startedAt: Date?
    var endedAt: Date?
    
    @ObservationIgnored private var wasRecording = false
    @ObservationIgnored private var stopRequested = false
    @ObservationIgnored private let mic = Microphone()
    
    private static var loading: Task<SoundIdentifier, Error>?

    static func model() async throws -> SoundIdentifier {
        let task = loading ?? Task.detached {
            try SoundIdentifier()
        }
        loading = task
        do {
            return try await task.value
        } catch {
            loading = nil
            throw error
        }
    }
    
    func listen() async {
        guard !isListening else {
            return
        }
        
        isListening = true
        wasRecording = true
        stopRequested = false
        matches = []
        levels = []
        status = "Getting ready"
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
            let model = try await Self.model()
            var tally = Tally(classCount: model.classes.count)
            
            let windows = try await mic.start {
                [weak self] new in
                
                Task {
                    @MainActor [weak self] in
                    
                    await self?.addLevels(new)
                }
            }
            startedAt = .now
            status = "Listening"
            if stopRequested {
                mic.stop()
            }
            
            let limit = Task {
                try? await Task.sleep(for: .seconds(120))
                if !Task.isCancelled {
                    stop()
                }
            }
            defer { limit.cancel() }

            for await window in windows {
                let probs = try await model.probabilities(window)
                tally.add(probs, classes: model.classes)
            }

            await conclude(tally, model.classes)
        } catch {
            print("Listen error:", error)
            status = "Couldn't listen"
        }
    }
    
    func stop() {
        stopRequested = true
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
    
    func identify(file url: URL) async {
        await analyze {
            let access = url.startAccessingSecurityScopedResource()
            defer {
                if access {
                    url.stopAccessingSecurityScopedResource()
                }
            }
            return try loadAudio32k(url)
        }
    }

    func identify(video url: URL) async {
        await analyze {
            try await loadVideoAudio32k(url)
        }
        try? FileManager.default.removeItem(at: url)
    }
    
    func analyze(_ load: @escaping @Sendable () async throws -> [Float]) async {
        guard !isListening, !isAnalyzing else {
            return
        }
        isAnalyzing = true
        wasRecording = false
        matches = []
        startedAt = nil
        endedAt = nil
        status = "Analyzing"
        defer {
            isAnalyzing = false
        }
        
        do {
            let samples = try await Task.detached {
                try await load()
            }.value
            
            endedAt = .now
            startedAt = Date.now.addingTimeInterval(
                -Double(samples.count) / Spectrogram.sampleRate
            )
            
            let model = try await Self.model()
            var tally = Tally(classCount: model.classes.count)
            
            let size = Spectrogram.windowSamples
            let hop = size / 2
            if samples.count >= 32_000 {
                for start in stride(from: 0, to: samples.count, by: hop) {
                    if start > 0 && samples.count - start - hop < 32_000 {
                        break
                    }
                    
                    let window = Array(samples[start..<min(start + size, samples.count)])
                    tally.add(try await model.probabilities(window), classes: model.classes)
                }
            }
            await conclude(tally, model.classes)
        } catch {
            print("File error:", error)
            status = "Couldn't read that file"
        }
    }
    
    private func conclude(_ tally: Tally, _ classes: [String]) async {
        if tally.heard == 0 {
            status = "Too short. Try again"
        } else if tally.used == 0 {
            status = "No animal detected"
        } else {
            await show(tally.average, classes)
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
        
        if probs[best] < IDSettings.cutoff {
            status = wasRecording ? "Not sure. Try moving closer" : "Not sure about this one"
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
