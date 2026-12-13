import SwiftUI
import Charts

/// 0–10 picker. The important line in the plan sits between 2 and 3.
struct PainScorePicker: View {
    let title: String
    @Binding var value: Int?

    private func color(_ score: Int) -> Color {
        if score <= 2 { return Theme.success }
        if score <= 3 { return Theme.ready }
        return Theme.red
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 14, weight: .semibold))
                Spacer()
                if let value {
                    Text(value <= 2 ? "Keep going" : (value == 3 ? "Stop running, walk" : "Stop"))
                        .font(.system(size: 11, weight: .bold)).foregroundStyle(color(value))
                }
            }
            HStack(spacing: 4) {
                ForEach(0...10, id: \.self) { score in
                    Button { value = value == score ? nil : score } label: {
                        Text("\(score)").font(Theme.numerals(13, weight: .bold)).monospacedDigit()
                            .frame(maxWidth: .infinity).frame(height: 32)
                            .foregroundStyle(value == score ? Color.black.opacity(0.85) : .primary)
                            .background(value == score ? color(score) : Color.primary.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }.buttonStyle(.plain)
                        .accessibilityLabel("\(title) \(score) out of 10")
                }
            }
        }
    }
}

struct LogView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var searchProgress = false
    @State private var mode = 0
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
                    if store.logs.isEmpty {
                        ContentUnavailableView("Nothing logged yet", systemImage: "chart.line.uptrend.xyaxis",
                            description: Text("Finish a workout or log bouldering from Gym."))
                            .padding(.top, 40)
                    } else if mode == 0 {
                        TrophyCard()
                        sessions
                    } else if mode == 1 {
                        progress
                    } else {
                        painHistory
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(AmbientBackground())
            .navigationTitle("Log")
            .sheet(item: $editingPain) { log in
                PainEditor(log: log).presentationDetents([.medium, .large])
            }
        }
    }

    // MARK: Sessions

    private var sessions: some View {
        LazyVStack(spacing: 10) {
            ForEach(store.logs) { log in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        let tint = log.kind == .bouldering ? Theme.purple : (log.kind == .run ? Theme.blue : Theme.accent)
                        Image(systemName: log.kind == .bouldering ? "figure.climbing" : (log.kind == .run ? "figure.run" : "dumbbell.fill"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(tint)
                            .frame(width: 40, height: 40)
                            .glass(tint, radius: 20)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(log.title).font(.system(size: 16, weight: .bold, design: .rounded))
                            Text(log.date, format: .dateTime.weekday(.wide).day().month().hour().minute())
                                .font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if log.duration > 0 { Text(minutesText(log.duration)).font(Theme.numerals(14)).foregroundStyle(.secondary) }
                    }
                    if log.kind != .run {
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
                                    .font(.system(size: 13, weight: .semibold))
                            }.buttonStyle(.bordered).tint(Theme.ready)
                        }
                    }
                }
                .padding(16).panel()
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
            Text(label).font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            Text(value.map { "\($0)" } ?? "–").font(Theme.numerals(16, weight: .heavy))
                .foregroundStyle(value.map { $0 <= 2 ? Theme.success : ($0 == 3 ? Theme.ready : Theme.red) } ?? .secondary)
        }.frame(maxWidth: .infinity).padding(.vertical, 8)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                    }.padding(14).glass(radius: 18)
                }.buttonStyle(PressStyle())
                .sheet(isPresented: $searchProgress) {
                    ProgressSearch(names: names, selection: $exerciseName)
                }
                if let first = points.first, let last = points.last {
                    let change = last.weight - first.weight
                    Text(change == 0 ? "Steady at \(formatKg(last.weight)) kg"
                         : "\(change > 0 ? "+" : "")\(formatKg(change)) kg since \(first.date.formatted(.dateTime.day().month()))")
                        .font(.system(size: 13, weight: .semibold))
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
                    }.font(.system(size: 13)).foregroundStyle(.secondary)
                }
            }
            .padding(18).panel()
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
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }.padding(18).panel()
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
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                    PainScorePicker(title: "Last interval", value: $pain.lastInterval)
                    PainScorePicker(title: "Right after", value: $pain.rightAfter)
                    PainScorePicker(title: "Next morning, on waking", value: $pain.onWaking)
                    PainScorePicker(title: "An hour later", value: $pain.hourLater)
                }.padding(20)
            }
            .background(AmbientBackground())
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
struct TrophyCard: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        let week = Achievements.sessionsThisWeek(store.logs)
        let streak = Achievements.weekStreak(store.logs)
        let records = Achievements.bests(store.logs).count
        let volume = Achievements.totalVolume(store.logs)
        return VStack(spacing: 14) {
            HStack(spacing: 10) {
                tile("flame.fill", Theme.red, "\(streak)", streak == 1 ? "week streak" : "weeks streak")
                tile("target", Theme.lime, "\(week)/\(store.weeklyGoal)", "this week")
                tile("trophy.fill", Theme.orange, "\(records)", "records")
            }
            HStack {
                Label("\(store.logs.count) sessions", systemImage: "checkmark.seal.fill")
                Spacer()
                Label("\(formatThousands(volume)) kg lifted", systemImage: "scalemass.fill")
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
        }
        .padding(16).panel()
    }

    private func tile(_ icon: String, _ color: Color, _ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(color)
            Text(value).font(Theme.numerals(22)).monospacedDigit()
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12).glass(color, radius: 18)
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
