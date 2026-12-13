import SwiftUI
import Charts

/// 0–10 picker. The important line in the plan sits between 2 and 3.
struct PainScorePicker: View {
    let title: String
    @Environment(\.colorScheme) private var scheme
    @Binding var value: Int?

    private func color(_ score: Int) -> Color {
        if score <= 2 { return Theme.success }
        if score <= 3 { return Theme.ready }
        return Theme.red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                if let value {
                    Text(value <= 2 ? "Keep going" : (value == 3 ? "Stop running, walk" : "Stop"))
                        .font(.system(size: 11, weight: .bold)).foregroundStyle(color(value))
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 5)], spacing: 5) {
                ForEach(0...10, id: \.self) { score in
                    Button { value = value == score ? nil : score } label: {
                        Text("\(score)").font(Theme.numerals(13, weight: .bold)).monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(value == score ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
                            .background(value == score ? Theme.accent : Theme.surface,
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }.buttonStyle(.plain)
                        .accessibilityLabel("\(title) \(score) out of 10")
                        .accessibilityAddTraits(value == score ? .isSelected : [])
                }
            }
        }
    }
}

struct LogView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var searchProgress = false
    @State private var mode = 0
    @State private var expanded = Set<UUID>()
    @State private var exerciseName = ""
    @State private var editingPain: SessionLog?

    private var exerciseNames: [String] {
        var seen = Set<String>()
        var names: [String] = []
        for log in store.logs where log.kind == .gym {
            for entry in log.exercises where !entry.isRehab && !seen.contains(entry.name) {
                seen.insert(entry.name)
                names.append(entry.name)
            }
        }
        return names
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("View", selection: $mode) {
                        Text("Sessions").tag(0)
                        Text("Progress").tag(1)
                        Text("Pain").tag(2)
                    }.pickerStyle(.segmented)
                    if mode == 0 && store.logs.isEmpty {
                        VStack(spacing: 14) {
                            HStack(spacing: 10) {
                                ActivityMark(icon: "dumbbell.fill", tint: Theme.lime)
                                ActivityMark(icon: "figure.run", tint: Theme.blue)
                                ActivityMark(icon: "figure.climbing", tint: Theme.purple)
                            }
                            Text("Your training history").font(.title3.weight(.semibold))
                            Text("Finish a workout or log bouldering from Gym to see your first session here.")
                                .font(.subheadline).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).frame(maxWidth: 280)
                        }.padding(.top, 60)
                    } else if mode == 0 {
                        TrainingSummary()
                        sessions
                    } else if mode == 1 {
                        progress
                    } else {
                        painHistory
                    }
                }
                .padding(.horizontal, Theme.gutter).padding(.vertical, 12)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Log").navigationBarTitleDisplayMode(.inline)
            .sheet(item: $editingPain) { log in
                PainEditor(log: log).presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: Sessions

    private var sessions: some View {
        LazyVStack(spacing: 0) {
            ForEach(store.logs) { log in
                VStack(alignment: .leading, spacing: 10) {
                    if log.exercises.isEmpty {
                        sessionHeader(log)
                    } else {
                        Button {
                            withAnimation(.easeOut(duration: 0.18)) {
                                if expanded.contains(log.id) { expanded.remove(log.id) }
                                else { expanded.insert(log.id) }
                            }
                        } label: { sessionHeader(log) }
                        .buttonStyle(.plain)
                        .accessibilityHint(expanded.contains(log.id) ? "Hide exercises" : "Show exercises")
                    }
                    if expanded.contains(log.id) {
                        ForEach(log.exercises) { entry in
                            HStack {
                                Text(entry.name).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Spacer()
                                Text("\(entry.kind.format(entry.topWeight)) · \(entry.sets.map { String($0.reps) }.joined(separator: "/"))")
                                    .font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4).tapArea()
                            .changeExercise(group: ExerciseLibrary.group(of: entry.name),
                                                    excluding: Set(log.exercises.map { $0.name.lowercased() })) { template in
                                    store.renameLoggedExercise(logID: log.id, entryID: entry.id, to: template)
                                }
                        }
                    } else if let pain = log.pain {
                        painSummary(pain)
                        if !pain.isComplete {
                            Button { editingPain = log } label: {
                                Label("Add morning scores", systemImage: "sunrise")
                                    .font(.footnote.weight(.medium))
                            }.buttonStyle(.bordered).tint(Theme.ready)
                        }
                    }
                }
                .dividedRow()
                .contextMenu {
                    if log.kind == .run {
                        Button { editingPain = log } label: { Label("Edit pain scores", systemImage: "pencil") }
                    }
                    Button(role: .destructive) { store.logs.removeAll { $0.id == log.id } } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
    }

    private func sessionHeader(_ log: SessionLog) -> some View {
        HStack(spacing: 12) {
            switch log.kind {
            case .run: ActivityMark(icon: "figure.run", tint: Theme.blue)
            case .gym: ActivityMark(icon: "dumbbell.fill", tint: Theme.lime)
            case .bouldering: ActivityMark(icon: "figure.climbing", tint: Theme.purple)
            case .timer: ActivityMark(icon: "timer", tint: Theme.orange)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(log.title).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                Text(log.date, format: .dateTime.weekday().day().month().hour().minute())
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if log.duration > 0 {
                Text(minutesText(log.duration)).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
            }
            if !log.exercises.isEmpty {
                Image(systemName: expanded.contains(log.id) ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
        }.frame(minHeight: 44).tapArea()
    }

    private func painSummary(_ pain: PainCheck) -> some View {
        HStack(spacing: 8) {
            painChip("Last", pain.lastInterval)
            painChip("After", pain.rightAfter)
            painChip("Waking", pain.onWaking)
            painChip("+1 h", pain.hourLater)
        }
    }
    private func painChip(_ label: String, _ value: Int?) -> some View {
        VStack(spacing: 3) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value.map { "\($0)" } ?? "–").font(Theme.numerals(16, weight: .heavy))
                .foregroundStyle(value.map { $0 <= 2 ? Theme.success : ($0 == 3 ? Theme.ready : Theme.red) } ?? .secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 8)

    }

    // MARK: Progress

    @ViewBuilder private var progress: some View {
        let names = exerciseNames
        if names.isEmpty {
            ContentUnavailableView("No gym sessions yet", systemImage: "dumbbell").padding(.top, 30)
        } else {
            let selected = names.contains(exerciseName) ? exerciseName : names[0]
            let points = Progression.history(of: selected, in: store.logs)
            VStack(alignment: .leading, spacing: 14) {
                Button { searchProgress = true } label: {
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(Theme.accent)
                        Text(selected).font(.headline).foregroundStyle(.primary)
                        Spacer()
                    }.frame(minHeight: 44).padding(.horizontal, 14).padding(.vertical, 4).glass(radius: 18)
                }.buttonStyle(PressStyle())
                .sheet(isPresented: $searchProgress) {
                    ProgressSearch(names: names, selection: $exerciseName)
                }
                if let first = points.first, let last = points.last {
                    let change = last.weight - first.weight
                    Text(change == 0 ? "Steady at \(formatKg(last.weight)) kg"
                         : "\(change > 0 ? "+" : "")\(formatKg(change)) kg since \(first.date.formatted(.dateTime.day().month()))")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(change > 0 ? Theme.success : .secondary)
                }
                Chart {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                        LineMark(x: .value("Date", point.date), y: .value("Weight", point.weight))
                            .foregroundStyle(Theme.accent)
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Date", point.date), y: .value("Weight", point.weight))
                            .foregroundStyle(Theme.accent)
                    }
                }
                .chartYAxisLabel("kg")
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 220)
                ForEach(Array(points.reversed().enumerated()), id: \.offset) { _, point in
                    HStack {
                        Text(point.date, format: .dateTime.day().month().year())
                        Spacer()
                        Text("\(formatKg(point.weight)) kg × \(point.reps)").monospacedDigit()
                    }.font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 8)
        }
    }

    // MARK: Pain

    @ViewBuilder private var painHistory: some View {
        let runs = store.logs.filter { $0.kind == .run && $0.pain?.worst != nil }.sorted { $0.date < $1.date }
        let scores: [(date: Date, worst: Int)] = runs.map { ($0.date, $0.pain?.worst ?? 0) }
        if runs.isEmpty {
            ContentUnavailableView("No run sessions yet", systemImage: "figure.run",
                description: Text("Runs from the Run tab ask for your scores when you finish.")).padding(.top, 30)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                SmallLabel(title: "Worst score per run")
                Chart {
                    RuleMark(y: .value("Limit", 2.5))
                        .foregroundStyle(Theme.ready.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    ForEach(Array(scores.enumerated()), id: \.offset) { _, score in
                        BarMark(x: .value("Date", score.date, unit: .day), y: .value("Score", score.worst))
                            .foregroundStyle(score.worst <= 2 ? Theme.success : (score.worst == 3 ? Theme.ready : Theme.red))
                            .cornerRadius(4)
                    }
                }
                .chartYScale(domain: 0...10)
                .frame(height: 200)
                Text("The line marks the 2–3 boundary: up to 2 you keep going, 3 or more you stop running.")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(.vertical, 8)
        }
    }
}

private struct PainEditor: View {
    let log: SessionLog
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var pain = PainCheck()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(log.date, format: .dateTime.weekday(.wide).day().month())
                        .font(.footnote).foregroundStyle(.secondary)
                    PainScorePicker(title: "Last interval", value: $pain.lastInterval)
                    PainScorePicker(title: "Right after", value: $pain.rightAfter)
                    PainScorePicker(title: "Next morning, on waking", value: $pain.onWaking)
                    PainScorePicker(title: "An hour later", value: $pain.hourLater)
                }.padding(20)
            }
            .background(Theme.background)
            .navigationTitle(log.title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.updatePain(pain, for: log.id); dismiss() }
                }
            }
            .onAppear { pain = log.pain ?? PainCheck() }
        }
    }
}


/// Streak, weekly goal, sessions and records at a glance.
struct TrainingSummary: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        let week = Achievements.sessionsThisWeek(store.logs)
        let streak = Achievements.weekStreak(store.logs)
        let records = Achievements.bests(store.logs).count
        let volume = Achievements.totalVolume(store.logs)
        return VStack(spacing: 12) {
            HStack(spacing: 8) {
                metric("target", Theme.lime, "\(week)/\(store.weeklyGoal)", "This week")
                metric("flame.fill", Theme.orange, "\(streak)", "Streak (wk)")
                metric("trophy.fill", Theme.purple, "\(records)", "Records")
            }
            Divider()
            Text("\(store.logs.count) sessions · \(formatThousands(volume)) kg lifted")
                .font(.footnote).foregroundStyle(.secondary)
        }.padding(18).glass(radius: 24)
    }

    private func metric(_ icon: String, _ tint: Color, _ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).foregroundStyle(tint).font(.title3).padding(.bottom, 4)
            Text(value).font(.title2.weight(.medium).monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

private struct ProgressSearch: View {
    let names: [String]
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let results = names.filter { ExerciseLibrary.matches($0, query: query, group: ExerciseLibrary.group(of: $0)) }
        NavigationStack {
            List(results, id: \.self) { name in
                Button(name) { selection = name; dismiss() }
            }
            .overlay { if results.isEmpty { ContentUnavailableView.search(text: query) } }
            .navigationTitle("Progress").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Exercise or muscle group")
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}
