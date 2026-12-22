import SwiftUI

struct Modal<Content: View, Footer: View>: View {
    let onClose: () -> Void
    let content: Content
    let footer: Footer

    @State private var dragOffset: CGFloat = 0

    init(
        onClose: @escaping () -> Void,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer
    ) {
        self.onClose = onClose
        self.content = content()
        self.footer = footer()
    }
    
    private var dismissGesture: some Gesture {
        DragGesture(coordinateSpace: .global)
            .onChanged {
                value in
                
                dragOffset = max(0, value.translation.height)
            }
            .onEnded {
                value in
                
                let closed = value.translation.height > 100
                    || value.predictedEndTranslation.height > 200

                if closed {
                    onClose()
                } else {
                    withAnimation(Motion.panel) {
                        dragOffset = 0
                    }
                }
            }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Capsule()
                    .fill(Color.handle)
                    .frame(width: Size.handleWidth, height: Size.extraSmall)
                Spacer()
            }
            .padding(.vertical, Size.medium)
            .contentShape(Rectangle())

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            footer
                .padding(.top, Size.medium)
                .padding(.bottom, Size.extraLarge)
        }
        .padding(.horizontal, Size.extraLarge)
        .background(
            RoundedRectangle(cornerRadius: Radius.card)
                .fill(Color.surface)
        )
        .frame(maxWidth: .infinity, maxHeight: Size.spotModalMaxHeight, alignment: .bottom)
        .appShadow()
        .offset(y: dragOffset)
        .padding(Size.pagePadding)
        .gesture(dismissGesture)
        .transition(.move(edge: .bottom))
    }
}


extension Modal where Footer == EmptyView {
    init(onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(onClose: onClose, content: content, footer: { EmptyView() })
    }
}

struct DayCard: View {
    let entry: DayEntry
    var limit = 3
    var isExpandable = true

    @State private var isExpanded = false

    private var visibleFinds: [Find] {
        isExpanded ? entry.finds : Array(entry.finds.prefix(limit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Size.small) {
            Text(entry.day.formatted(date: .abbreviated, time: .omitted))
                .font(.besleyMedium(Font.body))
                .foregroundStyle(Color.textPrimary)
                .lineHeight(.tight)

            ForEach(visibleFinds, id: \.speciesId) { find in
                HStack {
                    Text(find.speciesName)
                        .font(.manropeRegular(Font.bodySmall))
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Text("×\(find.amount)")
                        .font(.manropeMedium(Font.bodySmall))
                        .monospacedDigit()
                        .foregroundStyle(Color.textSecondary)
                }
            }

            if entry.finds.count > limit {
                if isExpandable {
                    Button {
                        withAnimation(Motion.panel) {
                            isExpanded.toggle()
                        }
                    } label: {
                        Text(isExpanded ? "Show less" : "Show \(entry.finds.count - limit) more")
                            .font(.manropeBold(Font.bodySmall))
                            .foregroundStyle(Color.accent)
                            .frame(maxWidth: .infinity, minHeight: Size.tapTarget)
                            .contentShape(Rectangle())
                    }
                } else {
                    Text("+\(entry.finds.count - limit) more")
                        .font(.manropeRegular(Font.label))
                        .foregroundStyle(Color.textSecondary)
                }
            }

            if !entry.checkedDomains.isEmpty {
                let names = entry.checkedDomains.compactMap { id in
                    domains.first { $0.id == id }?.title.lowercased()
                }
                Text("\(entry.finds.isEmpty ? "Checked" : "Also checked"): \(names.joined(separator: ", ")), nothing")
                    .font(.manropeRegular(Font.label))
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(Size.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bordered(.background, Radius.tile)
    }
}

struct SpotModal: View {
    @Environment(SpotStore.self) private var store

    let spot: Spot
    let onClose: () -> Void
    let onLog: () -> Void
    let onOpenSpot: () -> Void

    var body: some View {
        let days = store.days(for: spot)
        let best = store.reliabilities(for: spot).first { $0.reliability.hasEnoughData }

        Modal(onClose: onClose) {
            Text(spot.name)
                .font(.besleyBold(Font.title))
                .foregroundStyle(Color.textPrimary)
            Text(days.isEmpty
                 ? "No days logged yet"
                 : "\(days.count) \(days.count == 1 ? "day" : "days") logged"
            )
            .font(.manropeRegular(Font.body))
            .foregroundStyle(Color.textSecondary)
            
            if let best {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Most reliable")
                            .font(.manropeRegular(Font.label))
                            .foregroundStyle(Color.textSecondary)
                        Text(best.name)
                            .font(.besleyMedium(Font.body))
                            .foregroundStyle(Color.textPrimary)
                            .lineLimit(1)
                    }
                    Spacer()
                    ScoreRing(
                        score: best.reliability.score,
                        range: best.reliability.interval
                    )
                }
                .padding(.top, Size.medium)
            }
            
            if !days.isEmpty {
                VStack(spacing: Size.small) {
                    ForEach(days.prefix(best == nil ? 2 : 1)) {
                        entry in

                        DayCard(entry: entry, limit: 2, isExpandable: false)
                    }
                }
                .padding(.top, Size.medium)
            }
        } footer: {
            HStack(spacing: Size.small) {
                Button(action: onOpenSpot) {
                    Text("Open spot")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.surface)
                        .frame(maxWidth: .infinity)
                        .padding(Size.medium)
                        .background {
                            RoundedRectangle(cornerRadius: Radius.tile)
                                .fill(Color.accent)
                        }
                }
                
                Button(action: onLog) {
                    Text("Log")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.surface)
                        .frame(width: Size.logButtonWidth)
                        .padding(Size.medium)
                        .background {
                            RoundedRectangle(cornerRadius: Radius.tile)
                                .fill(Color.textPrimary)
                        }
                }
            }
        }
        .task(id: spot.id) {
            await store.loadPhenology(for: spot)
        }
    }
}

struct LogChoiceModal: View {
    let onFound: () -> Void
    let onNothing: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        Modal(onClose: onCancel) {
            Text("Log a visit")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
        } footer: {
            VStack(spacing: Size.small) {
                Button(action: onFound) {
                    Text("Found something")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.surface)
                        .frame(maxWidth: .infinity)
                        .padding(Size.medium)
                        .background {
                            RoundedRectangle(cornerRadius: Radius.tile)
                                .fill(Color.accent)
                        }
                }
                
                Button(action: onNothing) {
                    Text("Checked, nothing")
                        .font(.manropeBold(Font.body))
                        .foregroundStyle(Color.surface)
                        .frame(maxWidth: .infinity)
                        .padding(Size.medium)
                        .background {
                            RoundedRectangle(cornerRadius: Radius.tile)
                                .fill(Color.textPrimary)
                        }
                }
            }
        }
    }
}

struct SaveSpotModal: View {
    @FocusState private var focused: Bool
    @Binding var name: String
    
    let isSaving: Bool
    let onSave: () -> Void
    let onCancel: () -> Void
    let onTeach: () -> Void

    var body: some View {
        Modal(onClose: onCancel) {
            Text("Pin this spot")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)

            TextField("Name this spot", text: $name)
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textPrimary)
                .focused($focused)
                .submitLabel(.done)
                .padding(Size.medium)
                .bordered(.background, Radius.tile)
                .padding(.top, Size.small)
        } footer: {
            VStack(spacing: Size.small) {
                CustomButton("Teach me this spot", color: Color.textPrimary) {
                    onTeach()
                    focused = false
                }
                
                CustomButton("Drop Pin", action: onSave)
                .disabled(isSaving)
                .opacity(isSaving ? 0.4 : 1)
            }
        }
    }
}

struct CheckedNothingModal: View {
    @State private var selected: Set<String> = []
    
    let isSaving: Bool
    let onSave: (Set<String>) -> Void
    let onCancel: () -> Void
    
    var body: some View {
        Modal(onClose: onCancel) {
            Text("Checked, nothing")
                .font(.besleyMedium(Font.title))
                .foregroundStyle(Color.textPrimary)
            Text("What were you looking for?")
                .font(.manropeRegular(Font.body))
                .foregroundStyle(Color.textSecondary)
            
            DomainPicker(selection: $selected, fill: Color.background)
                .padding(.top, Size.medium)
        } footer: {
            CustomButton("Save") {
                onSave(selected)
            }
            .disabled(selected.isEmpty || isSaving)
            .opacity(selected.isEmpty || isSaving ? 0.4 : 1)
        }
    }
}
