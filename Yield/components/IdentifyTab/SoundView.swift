import SwiftUI

struct SoundView: View {
    @State private var listener = SoundListener()
    
    var body: some View {
        VStack(spacing: Size.large) {
            if listener.matches.isEmpty {
                listeningCard
            } else {
                results
            }

            controls
        }
        .onDisappear {
            listener.stop()
        }
    }
    
    private var listeningCard: some View {
        VStack(spacing: Size.large) {
            waveform
            Text(listener.status)
                .font(.besleyMedium(Font.subtitle))
                .foregroundStyle(Color.textPrimary)
            Text("Point your phone toward the sound and stay quiet while you record the call")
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

        return HStack(spacing: 3) {
            ForEach(bars.indices, id: \.self) { index in
                let level = CGFloat(bars[index])
                Capsule()
                    .fill(Color.accent)
                    .frame(height: max(4, level * level * Size.emptyGraphic))
            }
        }
        .frame(height: Size.emptyGraphic)
        .animation(.linear(duration: 0.05), value: listener.levels)
    }

    private var results: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Size.small) {
                Text(listener.status)
                    .font(.besleyMedium(Font.heading))
                    .foregroundStyle(Color.textPrimary)

                ForEach(listener.matches) { match in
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
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
    
    private var controls: some View {
        HStack {
            Group {
                if let start = listener.startedAt {
                    Text(
                        timerInterval: start...Date.distantFuture,
                        pauseTime: listener.endedAt,
                        countsDown: false
                    )
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                } else {
                    Text("")
                }
            }
            .frame(maxWidth: .infinity)

            micButton
            
            Group {
                if let start = listener.startedAt {
                    Text(
                        timerInterval: start...Date.distantFuture,
                        pauseTime: listener.endedAt,
                        countsDown: false
                    )
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                } else {
                    Text("")
                }
            }
            .hidden()
            .frame(maxWidth: .infinity)
        }
        .font(.manropeRegular(Font.bodySmall))
        .foregroundStyle(Color.textSecondary)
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
}
