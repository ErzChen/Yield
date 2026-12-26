import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import AVFoundation

struct PickedVideo: Transferable {
    let url: URL
    
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) {
            video in
            
            SentTransferredFile(video.url)
        } importing: {
            received in
            
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension)
            
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedVideo(url: copy)
        }
    }
}

struct SoundView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var listener = SoundListener()
    @State private var videoItem: PhotosPickerItem?
    @State private var player: AVPlayer?
    @State private var addingSpecies: SpeciesSummary?
    @State private var isImporting = false
    @State private var isPickingVideo = false
    @State private var showsResults = false

    private var isSettling: Bool {
        !listener.matches.isEmpty && !showsResults
    }
    
    private var hint: String {
        if listener.isListening {
            return "Stay quiet and point your phone speakers toward the sound. Recording automatically stops after 2 minutes"
        }
        if listener.isAnalyzing {
            return "This takes a few seconds"
        }
        return "Tap the mic to record, or open an audio file or a video"
    }
    
    var body: some View {
        VStack(spacing: Size.large) {
            ZStack {
                if showsResults && !listener.matches.isEmpty {
                    results
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .move(edge: .bottom).combined(with: .opacity)
                        )
                } else {
                    listeningCard
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            controls
            
            if Demo.isOn {
                HStack(spacing: Size.small) {
                    CustomButton("Example 1", isOutlined: true) {
                        tryExample("example-sound-1")
                    }
                    CustomButton("Example 2", isOutlined: true) {
                        tryExample("example-sound-2")
                    }
                }
                .disabled(listener.isListening || listener.isAnalyzing)
            }
        }
        .completes(.sound)
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else {
                return
            }
            _ = try? await SoundListener.model()
        }
        .navigationDestination(item: $addingSpecies) {
            species in
            
            AddToSpotPage(species: species) {
                addingSpecies = nil
            }
        }
        .onDisappear {
            listener.stop()
        }
        .onChange(of: listener.status) {
            reveal()
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.audio]) {
            result in
            
            if case .success(let url) = result {
                Task {
                    await listener.identify(file: url)
                }
            }
        }
        .photosPicker(
            isPresented: $isPickingVideo,
            selection: $videoItem,
            matching: .videos
        )
        .onChange(of: videoItem) {
            guard let item = videoItem else {
                return
            }
            videoItem = nil
            Task {
                listener.status = "Opening video"
                if let video = try? await item.loadTransferable(type: PickedVideo.self) {
                    await listener.identify(video: video.url)
                } else {
                    listener.status = "Couldn't open that video"
                }
            }
        }
    }
    
    // MARK: Content

    private var listeningCard: some View {
        VStack(spacing: Size.large) {
            waveform
            Text(listener.status)
                .font(.besleyMedium(Font.subtitle))
                .foregroundStyle(Color.textPrimary)
            Text(hint)
                .font(.manropeRegular(Font.bodySmall))
                .foregroundStyle(Color.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var waveform: some View {
        let bars = [Float](
            repeating: 0,
            count: max(50 - listener.levels.count, 0)
        ) + listener.levels

        return HStack(spacing: isSettling ? 0 : 3) {
            ForEach(bars.indices, id: \.self) {
                index in
                
                let level = isSettling ? 0 : CGFloat(bars[index])
                Capsule()
                    .fill(Color.accent)
                    .frame(height: max(4, level * level * Size.emptyGraphic))
            }
        }
        .frame(height: Size.emptyGraphic)
        .animation(.linear(duration: 0.05), value: listener.levels)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.4),
            value: isSettling
        )
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.small) {
                Text(listener.status)
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)

                ForEach(listener.matches) {
                    match in
                    
                    HStack(spacing: Size.small) {
                        NavigationLink {
                            SpeciesDetailView(species: match.species)
                        } label: {
                            SpeciesRowCard(species: match.species)
                                .overlay(alignment: .trailing) {
                                    Text("\(Int((match.confidence * 100).rounded()))%")
                                        .font(.manropeMedium(Font.bodySmall))
                                        .monospacedDigit()
                                        .foregroundStyle(Color.textSecondary)
                                        .padding(.trailing, Size.large)
                                }
                        }
                        
                        Button {
                            addingSpecies = match.species
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: Size.iconInline, weight: .semibold))
                                .foregroundStyle(Color.surface)
                                .frame(width: Size.tapTarget, height: Size.tapTarget)
                                .background(Circle().fill(Color.accent))
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    private var controls: some View {
        HStack {
            importButton
            Spacer()
            micButton
                .disabled(listener.isAnalyzing)
            Spacer()
            Group {
                if let start = listener.startedAt {
                    Text(timerInterval: start...Date.distantFuture, pauseTime: listener.endedAt, countsDown: false)
                        .monospacedDigit()
                } else {
                    Text(" ")
                }
            }
            .font(.manropeRegular(Font.bodySmall))
            .foregroundStyle(Color.textSecondary)
            .frame(width: Size.tapTarget, height: Size.tapTarget)
        }
    }

    private var importButton: some View {
        Menu {
            Button("Audio file", systemImage: "waveform") {
                isImporting = true
            }
            Button("Video from Photos", systemImage: "video") {
                isPickingVideo = true
            }
        } label: {
            Image(systemName: "folder")
                .font(.system(size: Size.iconFeature))
                .foregroundStyle(Color.textPrimary)
                .frame(width: Size.tapTarget, height: Size.tapTarget)
        }
        .disabled(listener.isListening || listener.isAnalyzing)
    }
    
    private var micButton: some View {
        Button {
            if listener.isListening {
                listener.stop()
            } else {
                Task {
                    await listener.listen()
                }
            }
        } label: {
            Image(systemName: listener.isListening ? "stop.fill" : "mic.fill")
                .font(.system(size: Size.iconFeature))
                .foregroundStyle(Color.surface)
                .frame(width: Size.shutter, height: Size.shutter)
                .background(Circle().fill(Color.accent))
                .padding(Size.extraSmall)
                .overlay(Circle().strokeBorder(Color.accent, lineWidth: 2))
        }
    }
    
    // MARK: Helpers
    
    private func tryExample(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else {
            print("Missing example:", name)
            return
        }

        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player?.pause()
        player = AVPlayer(url: url)
        player?.play()

        Task {
            await listener.identify(file: url)
        }
    }
    
    private func reveal() {
        guard !listener.matches.isEmpty else {
            showsResults = false
            return
        }
        guard !showsResults else {
            return
        }
        Task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 500))
            guard !listener.matches.isEmpty else {
                return
            }
            withAnimation(Motion.panel) {
                showsResults = true
            }
        }
    }
}
