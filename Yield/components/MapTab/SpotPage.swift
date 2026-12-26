import SwiftUI

struct DaysBar: View {
    let found: Int
    let total: Int
    var tint: Color = Color.accent

    private var fraction: Double {
        total > 0 ? min(Double(found) / Double(total), 1) : 0
    }

    var body: some View {
        Capsule()
            .fill(Color.border)
            .frame(height: Size.barHeight)
            .overlay(alignment: .leading) {
                GeometryReader {
                    proxy in

                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * fraction)
                }
            }
    }
}

struct DayDots: View {
    private let maxDots = 10
    
    let found: Int
    let total: Int

    var body: some View {
        if total > maxDots {
            DaysBar(found: found, total: total)
        } else {
            HStack(spacing: Size.extraSmall) {
                ForEach(0..<total, id: \.self) {
                    index in

                    Circle()
                        .fill(index < found ? Color.accent : Color.border)
                        .frame(width: Size.dayDot, height: Size.dayDot)
                }
            }
        }
    }
}

struct ScoreRing: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDrawn = false

    let score: Double?
    var range: (low: Double, high: Double)? = nil

    var body: some View {
        ZStack {
            if let range {
                Circle()
                    .trim(from: range.low, to: range.high)
                    .stroke(
                        Color.accent.opacity(0.35),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .padding(2)
                    .opacity(isDrawn ? 1 : 0)
                    .animation(
                        reduceMotion ? nil : Motion.fade.delay(0.9),
                        value: isDrawn
                    )
            }

            Circle()
                .stroke(Color.border, lineWidth: 4)
                .padding(Size.ringInset)

            Circle()
                .trim(from: 0, to: isDrawn ? score ?? 0 : 0)
                .stroke(
                    Color.accent,
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(Size.ringInset)
                .opacity(score == nil ? 0 : 1)
                .animation(
                    reduceMotion ? nil : .easeOut(duration: 0.7).delay(0.2),
                    value: isDrawn
                )
                .animation(
                    reduceMotion ? nil : .easeOut(duration: 0.7),
                    value: score
                )

            Text(score.map { "\(Int(($0 * 100).rounded()))%" } ?? "–")
                .font(.manropeBold(Font.caption))
                .monospacedDigit()
                .foregroundStyle(score == nil ? Color.textSecondary : Color.textPrimary)
        }
        .frame(width: Size.ringSize, height: Size.ringSize)
        .geometryGroup()
        .task {
            try? await Task.sleep(for: .milliseconds(100))
            isDrawn = true
        }
    }
}

struct SpeciesReliabilityRow: View {
    let row: SpeciesReliability

    var body: some View {
        HStack(alignment: .center, spacing: Size.medium) {
            VStack(alignment: .leading, spacing: Size.small) {
                Text(row.name)
                    .lineLimit(2)
                    .font(.besleyMedium(Font.body))
                    .foregroundStyle(Color.textPrimary)
                    .lineHeight(.normal)

                if let timing = row.timing, timing.years >= 2 {
                    Text(timing.start == timing.end
                         ? "Usually \(dayLabel(timing.start))"
                         : "Usually \(dayLabel(timing.start)) – \(dayLabel(timing.end))"
                    )
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
                }

                HStack(spacing: Size.small) {
                    DayDots(found: row.reliability.found, total: row.reliability.total)
                    Text("\(row.reliability.found) of \(row.reliability.total) days")
                        .font(.manropeRegular(Font.label))
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize()
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(row.typicalAmount.map { String($0) } ?? "–")
                .font(.manropeMedium(Font.body))
                .monospacedDigit()
                .foregroundStyle(row.typicalAmount == nil ? Color.textSecondary : Color.textPrimary)
                .frame(width: Size.amountColumn, alignment: .trailing)

            ScoreRing(
                score: row.reliability.hasEnoughData ? row.reliability.score : nil,
                range: row.reliability.hasEnoughData ? row.reliability.interval : nil
            )
            .frame(width: Size.scoreColumn)
        }
        .padding(Size.small)
        .bordered(.background, Radius.tile)
    }
    
    func shiftText(_ shift: Int) -> String? {
        guard abs(shift) >= 7 else {
            return nil
        }
        
        return "Peaks \(abs(shift)) days \(shift < 0 ? "earlier" : "later") than regional sightings"
    }
}

struct SpotPage: View {
    @Environment(SpotStore.self) private var store
    @Environment(BannerCenter.self) private var banners
    @Environment(\.dismiss) private var dismiss

    @State private var showsOptions = false
    @State private var deleteRequested = false
    @State private var visibleRows = 5
    @State private var visibleDays = 10
    @State private var dayToDelete: DayEntry?
    
    private var current: Spot {
        store.spots.first { $0.id == spot.id } ?? spot
    }
    
    let spot: Spot
    
    var body: some View {
        let days = store.days(for: spot)
        let rows = store.reliabilities(for: spot)
        
        ScrollView {
            VStack(alignment: .leading, spacing: Size.extraLarge) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(current.name)
                        .font(.besleyBold(Font.title))
                        .foregroundStyle(Color.textPrimary)
                    Text(days.isEmpty
                         ? "No days logged yet"
                         : "\(days.count) \(days.count == 1 ? "day" : "days") logged"
                    )
                    .font(.manropeRegular(Font.body))
                    .foregroundStyle(Color.textSecondary)
                }
                
                if !rows.isEmpty {
                    VStack(alignment: .leading, spacing: Size.small) {
                        HStack(alignment: .lastTextBaseline, spacing: Size.extraSmall) {
                            Text("Reliability")
                                .font(.besleyMedium(Font.heading))
                                .foregroundStyle(Color.textPrimary)
                            InfoButton("Reliability cards") {
                                InfoEntry("Score", "How often this species turns up on a day you look for it. Recent visits count more.") {
                                    ScoreRing(score: 0.8)
                                }
                                InfoEntry("Uncertainty Arc", "The range of what the spot's actual score could be in. It narrows as you log more visits.") {
                                    ScoreRing(score: 0.8, range: (low: 0.45, high: 1.0))
                                }
                                InfoEntry("Days", "Days with a find out of days you looked. Visits on the same day count once.") {
                                    DayDots(found: 2, total: 3)
                                }
                                InfoEntry("Usual", "The typical amount on a day with a find.") {
                                    Text("5")
                                        .font(.manropeMedium(Font.body))
                                        .monospacedDigit()
                                        .foregroundStyle(Color.textPrimary)
                                }
                            }
                        }
                        
                        if rows.contains(where: { !$0.reliability.hasEnoughData }) {
                            Text("Scores appear after \(Reliability.minimumDays) days at a spot")
                                .font(.manropeRegular(Font.bodySmall))
                                .foregroundStyle(Color.textSecondary)
                        }

                        HStack(spacing: Size.medium) {
                            Spacer()
                            Text("Usual")
                                .frame(width: Size.amountColumn, alignment: .trailing)
                            Text("Score")
                                .frame(width: Size.scoreColumn)
                        }
                        .font(.manropeRegular(Font.label))
                        .foregroundStyle(Color.textSecondary)
                        .padding(.horizontal, Size.small)

                        ForEach(rows.prefix(visibleRows)) {
                            row in

                            SpeciesReliabilityRow(row: row)
                                .transition(.listRow)
                        }

                        ShowMoreButtons(
                            visible: $visibleRows,
                            total: rows.count,
                            step: 5
                        )
                    }
                }
                
                if !days.isEmpty {
                    VStack(alignment: .leading, spacing: Size.small) {
                        Text("History")
                            .font(.besleyMedium(Font.heading))
                            .foregroundStyle(Color.textPrimary)
                        
                        ForEach(days.prefix(visibleDays)) {
                            entry in

                            DayCard(
                                entry: entry,
                                onDeleteDay: { dayToDelete = entry }
                            )
                            .transition(.listRow)
                        }

                        ShowMoreButtons(
                            visible: $visibleDays,
                            total: days.count,
                            step: 10
                        )
                    }
                }
            }
            .padding(.horizontal, Size.pagePadding)
            .padding(.bottom, Size.pagePadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(Motion.panel, value: store.finds.count + store.checks.count)
        }
        .completes(.spot)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.background)
        .overlay {
            if let entry = dayToDelete {
                PopupModal(onCancel: { dayToDelete = nil }) {
                    close in

                    Text("Delete \(entry.day.formatted(date: .abbreviated, time: .omitted))?")
                        .font(.besleyMedium(Font.subtitle))
                        .foregroundStyle(Color.textPrimary)
                    Text("Everything logged here that day is deleted. This can't be undone")
                        .font(.manropeRegular(Font.body))
                        .foregroundStyle(Color.textSecondary)
                    HStack(spacing: Size.small) {
                        CustomButton("Cancel", color: Color.textPrimary) {
                            close { dayToDelete = nil }
                        }
                        CustomButton("Delete", color: Color.failure) {
                            close {
                                dayToDelete = nil
                                Task {
                                    if await !store.deleteDay(entry.day, at: current) {
                                        banners.show("Delete failed", style: .failure)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar {
            DismissButton()
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        showsOptions = true
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.textPrimary)
                }
            }
        }
        .fullScreenCover(isPresented: $showsOptions, onDismiss: {
            if deleteRequested {
                deleteRequested = false
                Task { await deleteSpot() }
            }
        }) {
            SpotOptionsDialog(
                spotName: current.name,
                onRename: {
                    name in
                    
                    Task {
                        if await !store.rename(current, to: name) {
                            banners.show("Rename failed", style: .failure)
                        }
                    }
                },
                onDelete: { deleteRequested = true }
            )
            .presentationBackground(.clear)
        }
        .task(id: rows.map(\.speciesId).sorted()) {
            await store.loadPhenology(for: spot)
        }
    }
    
    // MARK: Helpers
    
    private func deleteSpot() async {
        if await store.delete(current) {
            banners.show("Spot deleted")
            dismiss()
        } else {
            banners.show("Delete failed", style: .failure)
        }
    }
}
