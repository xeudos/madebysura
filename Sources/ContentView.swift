import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            GymView().tabItem { Label("Gym", systemImage: "dumbbell") }.tag(0)
            RunView().tabItem { Label("Run", systemImage: "figure.run") }.tag(1)
            TimerHome().tabItem { Label("Timer", systemImage: "timer") }.tag(2)
            LogView().tabItem { Label("Log", systemImage: "chart.line.uptrend.xyaxis") }.tag(3)
            SettingsView().tabItem { Label("Settings", systemImage: "slider.horizontal.3") }.tag(4)
        }
        .tint(Theme.accent)
        .alert("Storage unavailable", isPresented: Binding(
            get: { store.storageError != nil }, set: { if !$0 { store.storageError = nil } }
        )) {
            Button("OK") { store.storageError = nil }
        } message: { Text(store.storageError ?? "") }
    }
}

enum BlockSection: String, CaseIterable, Identifiable {
    case before, loop, after
    var id: String { rawValue }
    var title: String {
        switch self {
        case .before: return "Before · once"
        case .loop: return "Loop"
        case .after: return "After · once"
        }
    }
}

private struct BlockRef: Identifiable {
    let id: UUID
    let section: BlockSection
}

/// The timer builder: drag blocks to reorder, swipe to remove, tap to edit.
struct TimerHome: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var editing: BlockRef?
    @State private var showSession = false
    @State private var showSaved = false
    @State private var savedNote = false

    private func blocks(_ section: BlockSection) -> Binding<[TimerBlock]> {
        switch section {
        case .before: return $store.draft.before
        case .loop: return $store.draft.loop
        case .after: return $store.draft.after
        }
    }

    var body: some View {
        NavigationStack {
            List {
                summary
                    .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                ForEach(BlockSection.allCases) { section in
                    Section {
                        ForEach(blocks(section).wrappedValue) { block in
                            row(block, section: section)
                                .listRowInsets(EdgeInsets(top: 5, leading: 20, bottom: 5, trailing: 20))
                                .listRowBackground(Color.clear).listRowSeparator(.hidden)
                        }
                        .onMove { from, to in blocks(section).wrappedValue.move(fromOffsets: from, toOffset: to) }
                        .onDelete { offsets in blocks(section).wrappedValue.remove(atOffsets: offsets) }
                        addMenu(section)
                            .listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 10, trailing: 20))
                            .listRowBackground(Color.clear).listRowSeparator(.hidden)
                    } header: {
                        sectionHeader(section)
                    }
                }
                footer
                    .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 20, trailing: 20))
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .navigationTitle("Timer")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showSaved = true } label: { Label("Saved", systemImage: "square.stack") }
                        .accessibilityLabel("Saved timers")
                }
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if store.presets.contains(where: { $0.id == store.draft.id }) {
                            Button("Update this timer") { store.updateFavorite(); savedNote = true }
                        }
                        Button("Save as new timer") { store.savePreset(); savedNote = true }
                        Button("Start from default") { store.draft = Workout() }
                    } label: { Image(systemName: "star") }
                        .accessibilityLabel("Save timer")
                        .disabled(store.draft.validationMessage != nil)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                BigButton(title: store.draft.timedDuration == 0 ? "Start" : "Start · \(clockText(store.draft.timedDuration))") { showSession = true }
                    .disabled(store.draft.validationMessage != nil)
                    .opacity(store.draft.validationMessage == nil ? 1 : 0.45)
                    .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 12)
                    .frame(maxWidth: 600).frame(maxWidth: .infinity)
            }
            .sheet(item: $editing) { ref in
                BlockEditor(block: binding(ref)) .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showSaved) { LibraryView() }
            .fullScreenCover(isPresented: $showSession) {
                SessionScreen(workout: store.draft, cue: store.cue, countdownSeconds: store.countdownSeconds,
                              haptics: store.haptics, awake: store.keepAwake)
            }
            .alert("Timer saved", isPresented: $savedNote) {
                Button("Done", role: .cancel) {}
            } message: { Text("Find it under Saved, top left.") }
        }
    }

    private func binding(_ ref: BlockRef) -> Binding<TimerBlock> {
        let list = blocks(ref.section)
        return Binding(get: {
            list.wrappedValue.first { $0.id == ref.id } ?? TimerBlock(.work)
        }, set: { new in
            if let index = list.wrappedValue.firstIndex(where: { $0.id == ref.id }) { list.wrappedValue[index] = new }
        })
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("Timer name", text: $store.draft.name)
                .font(.system(size: 19, weight: .bold, design: .rounded))
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 4) {
                    SmallLabel(title: "Total time")
                    Text(clockText(store.draft.timedDuration))
                        .font(Theme.numerals(46, weight: .heavy)).tracking(-1.5).monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy, value: store.draft.timedDuration)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    SmallLabel(title: "Rounds")
                    HStack(spacing: 10) {
                        RoundIconButton(icon: "minus", size: 34) { store.draft.rounds = max(1, store.draft.rounds - 1) }
                            .accessibilityLabel("Fewer rounds")
                        Text("\(store.draft.rounds)").font(Theme.numerals(26, weight: .heavy)).monospacedDigit()
                            .frame(minWidth: 34)
                        RoundIconButton(icon: "plus", size: 34) { store.draft.rounds = min(99, store.draft.rounds + 1) }
                            .accessibilityLabel("More rounds")
                    }
                }
            }
            Text("The loop repeats every round. The last rest of the final round is skipped.")
                .font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .padding(20).panel()
    }

    private func sectionHeader(_ section: BlockSection) -> some View {
        HStack {
            Text(section == .loop ? "Loop × \(store.draft.rounds) rounds" : section.title)
                .font(.system(size: 13, weight: .semibold, design: .rounded)).textCase(.uppercase).tracking(1)
                .foregroundStyle(section == .loop ? Theme.accent : .secondary)
            Spacer()
            if section == .loop {
                Text("Hold and drag to reorder").font(.system(size: 10, weight: .medium)).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 4).padding(.top, 6)
    }

    private func row(_ block: TimerBlock, section: BlockSection) -> some View {
        let color = Theme.color(block.kind.phase)
        return Button { editing = BlockRef(id: block.id, section: section) } label: {
            HStack(spacing: 13) {
                Image(systemName: Theme.icon(block.kind.phase)).font(.system(size: 16, weight: .bold))
                    .foregroundStyle(color).frame(width: 40, height: 40)
                    .glass(color, radius: 14)
                VStack(alignment: .leading, spacing: 3) {
                    Text(block.label).font(.system(size: 16, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                    if block.kind == .exercise {
                        Text("8 reps · advance manually")
                    } else if block.kind == .stretch {
                        Text("\(block.count) × \(clockText(block.kind == .getReady ? 5 : block.seconds)) · \(block.gap) s to switch")
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                    } else if !block.name.isEmpty {
                        Text(block.kind.title).font(.system(size: 11, weight: .medium)).foregroundStyle(color)
                    }
                }
                Spacer(minLength: 8)
                Text(clockText(block.duration)).font(Theme.numerals(22, weight: .bold)).monospacedDigit()
                    .foregroundStyle(color)
                Image(systemName: "line.3.horizontal").font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .panel(radius: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            ForEach(BlockSection.allCases.filter { $0 != section }) { target in
                Button { move(block, from: section, to: target) } label: {
                    Label("Move to \(target == .loop ? "Loop" : target.title)", systemImage: "arrow.up.arrow.down")
                }
            }
            Button { blocks(section).wrappedValue.append(TimerBlock(block.kind, block.seconds, name: block.name,
                                                                     count: block.count, gap: block.gap)) } label: {
                Label("Duplicate", systemImage: "plus.square.on.square")
            }
            Button(role: .destructive) { blocks(section).wrappedValue.removeAll { $0.id == block.id } } label: {
                Label("Remove", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(block.label), \(block.duration) seconds")
    }

    private func move(_ block: TimerBlock, from: BlockSection, to: BlockSection) {
        blocks(from).wrappedValue.removeAll { $0.id == block.id }
        blocks(to).wrappedValue.append(block)
    }

    private func addMenu(_ section: BlockSection) -> some View {
        Menu {
            ForEach(BlockKind.allCases) { kind in
                Button {
                    let new = kind == .stretch ? TimerBlock.stretch : TimerBlock(kind)
                    blocks(section).wrappedValue.append(new)
                } label: { Label(kind.title, systemImage: Theme.icon(kind.phase)) }
            }
        } label: {
            Label("Add block", systemImage: "plus")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity).padding(.vertical, 10).tapArea()
        }
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Menu {
                ForEach(0...10, id: \.self) { seconds in
                    Button(seconds == 0 ? "Beeps off" : "\(seconds) beeps before the end") {
                        store.countdownSeconds = seconds
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "speaker.wave.2.fill")
                    Text(store.countdownSeconds == 0 ? "No end beeps" : "\(store.countdownSeconds) beeps at the end of warm up / cool down")
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11))
                }
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                .padding(14).panel(radius: 18)
            }
            if let message = store.draft.validationMessage {
                Text(message).font(.footnote).foregroundStyle(Theme.red)
            }
            Text("Get ready blocks beep every second. Swipe a block left to remove it.")
                .font(.system(size: 11)).foregroundStyle(.tertiary)
        }
    }
}

struct BlockEditor: View {
    @Binding var block: TimerBlock
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $block.kind) {
                        ForEach(BlockKind.allCases) { Label($0.title, systemImage: Theme.icon($0.phase)).tag($0) }
                    }
                    if block.kind != .stretch {
                        TextField("Name (optional), e.g. Squats", text: $block.name)
                    }
                }
                if block.kind == .exercise {
                    LabeledContent("Reps", value: "8")
                } else if block.kind == .getReady {
                    LabeledContent("Length", value: "5 s")
                } else {
                    Section {
                        DurationWheel(value: $block.seconds, minimum: 1, maximum: 3600)
                            .frame(height: 150)
                    } header: { Text(block.kind == .stretch ? "Each stretch" : "Length") }
                }
                if block.kind == .stretch {
                    Section {
                        Stepper("Stretches: \(block.count)", value: $block.count, in: 1...20)
                        Stepper("Switch time: \(block.gap) s", value: $block.gap, in: 0...20)
                    } footer: {
                        Text(Stretches.names.prefix(block.count).joined(separator: " · "))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .navigationTitle(block.label).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct DurationWheel: View {
    @Binding var value: Int
    var minimum = 0
    var maximum = 3600
    var body: some View {
        HStack(spacing: 0) {
            if maximum > 60 {
                Picker("Minutes", selection: Binding(get: { value / 60 }, set: {
                    value = min(maximum, max(minimum, $0 * 60 + value % 60))
                })) {
                    ForEach(0...(maximum / 60), id: \.self) { Text("\($0) min").tag($0) }
                }
            }
            Picker("Seconds", selection: Binding(get: { value % 60 }, set: {
                value = min(maximum, max(minimum, value / 60 * 60 + $0))
            })) {
                ForEach(0...min(59, maximum), id: \.self) { Text("\($0) sec").tag($0) }
            }
        }.pickerStyle(.wheel)
    }
}

