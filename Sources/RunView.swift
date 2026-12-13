import SwiftUI

/// The return-to-running plan: one "next run", pain-score check-ins and the full plan.
struct RunView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var activeRun: RunLaunch?

    private struct RunLaunch: Identifiable {
        let id = UUID()
        let stepID: String
        let workout: Workout
    }
    @State private var morning = PainCheck()
    @State private var verdict: RunVerdict?
    @State private var showPlan = false
    @State private var browsingPhase: Int?
    @State private var choosing: RunStep?

    private var step: RunStep { store.runStep }
    private var currentIndex: Int { RunPlan.index(of: store.runStepID) ?? 0 }
    private var sessionWorkout: Workout {
        var workout = step.workout
        if store.stretchFirst { workout.before.insert(TimerBlock.stretch, at: 0) }
        return workout
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let verdict { verdictBanner(verdict) }
                    if let pending = store.pendingMorningRun { morningCard(pending) }
                    nextRunCard
                }
                .padding(.horizontal, Theme.gutter).padding(.vertical, 12)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .overlay { if verdict == .green { ConfettiBurst(trigger: 0).ignoresSafeArea() } }
            .navigationTitle("Run").navigationBarTitleDisplayMode(.inline)
            .sensoryFeedback(.selection, trigger: store.runStepID) { _, _ in store.haptics }
            .onChange(of: store.runStepID) { _, _ in browsingPhase = nil }
            .sheet(isPresented: $showPlan) { planSheet }
        }
        // Present from the stable navigation root, not the scrolling content.
        .fullScreenCover(item: $activeRun) { launch in
            SessionScreen(workout: launch.workout, cue: store.cue, countdownSeconds: store.countdownSeconds,
                          haptics: store.haptics, awake: store.keepAwake, runStepID: launch.stepID)
        }
    }

    // MARK: Cards

    private var nextRunCard: some View {
        let workout = sessionWorkout
        return VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Label("Next run", systemImage: "figure.run").foregroundStyle(Theme.blue)
                    Spacer()
                    Text("Phase \(step.phase)").foregroundStyle(.secondary)
                }.font(.subheadline.weight(.semibold))
                VStack(alignment: .leading, spacing: 6) {
                    Text(step.title).font(Theme.numerals(33)).minimumScaleFactor(0.8)
                    Text(step.detail).font(.subheadline.weight(.medium)).foregroundStyle(Theme.blue)
                }
                WorkoutProfile(workout: step.workout).frame(height: 52)
                HStack(spacing: 0) {
                    stat("Total", clockText(workout.totalDuration))
                    stat("Running", clockText(step.workout.workDuration))
                    stat("Incline", "0%")
                }
            }.padding(20).glass(Theme.blue, radius: 26)
            VStack(spacing: 0) {
                Toggle(isOn: $store.stretchFirst) {
                    Label("Stretch first · 10 min", systemImage: "figure.flexibility")
                        .tint(Theme.mint)
                }.tint(Theme.mint).frame(minHeight: 58)
                    .accessibilityIdentifier("run.stretchFirst")
                Divider()
                Button {
                    browsingPhase = step.phase
                    showPlan = true
                } label: {
                    HStack {
                        Label("Training plan", systemImage: "list.bullet")
                        Spacer()
                        Text("\(currentIndex + 1) / \(RunPlan.steps.count)")
                            .monospacedDigit().foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                    }.frame(minHeight: 58).tapArea()
                }.buttonStyle(.plain).accessibilityIdentifier("run.plan")
            }.font(.body.weight(.medium)).padding(.horizontal, 18).glass(radius: 22)
            BigButton(title: "Start run", icon: "play.fill", color: Theme.blue) {
                activeRun = RunLaunch(stepID: step.id, workout: workout)
            }.accessibilityIdentifier("run.start")
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.title3, design: .rounded, weight: .medium))
                .monospacedDigit().contentTransition(.numericText())
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var planSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    planList
                    rulesCard
                }
                .padding(20).frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Training plan").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showPlan = false }
                }
            }
            .confirmationDialog(choosing.map { "Make \($0.title) your next run?\n\($0.detail)" } ?? "",
                                isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } }),
                                titleVisibility: .visible) {
                Button("Set as next run") {
                    if let choosing { store.runStepID = choosing.id; verdict = nil; showPlan = false }
                    choosing = nil
                }
                Button("Cancel", role: .cancel) { choosing = nil }
            }
        }
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("When to switch to walking", systemImage: "figure.walk")
                .font(.headline).foregroundStyle(Theme.ready)
            Text("Walk if pain rises above 2/10, builds with each interval or changes your stride.")
                .font(.subheadline)
            Divider()
            Label("Check the next morning", systemImage: "sunrise")
                .font(.headline)
            Text("If your ankle feels worse than usual, hold off on increasing the load. Count climbing and long days on your feet, too.")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                Label("Advance", systemImage: "arrow.up.circle.fill").foregroundStyle(Theme.lime)
                Label("Repeat", systemImage: "arrow.clockwise.circle.fill").foregroundStyle(Theme.orange)
                Label("Step back", systemImage: "arrow.down.circle.fill").foregroundStyle(Theme.red)
            }.font(.caption.weight(.medium))
        }.frame(maxWidth: .infinity, alignment: .leading).dividedRow()
    }

    private func morningCard(_ log: SessionLog) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Morning check", systemImage: "sunrise.fill")
                .font(.headline).foregroundStyle(Theme.ready)
            Text("\(log.title) · \(log.date.formatted(.dateTime.weekday(.wide).hour().minute()))")
                .font(.caption).foregroundStyle(.secondary)
            PainScorePicker(title: "On waking", value: $morning.onWaking)
            PainScorePicker(title: "An hour later", value: $morning.hourLater)
            BigButton(title: "Save morning scores", icon: "checkmark") {
                var pain = log.pain ?? PainCheck()
                pain.onWaking = morning.onWaking
                pain.hourLater = morning.hourLater
                withAnimation(.snappy) { verdict = store.updatePain(pain, for: log.id) }
                morning = PainCheck()
            }
            .disabled(morning.onWaking == nil)
        }
        .padding(16).glass(Theme.orange, radius: 22)
    }

    private func verdictBanner(_ verdict: RunVerdict) -> some View {
        let color: Color = verdict == .green ? Theme.success : (verdict == .orange ? Theme.ready : Theme.red)
        return HStack(spacing: 12) {
            Image(systemName: verdict == .green ? "arrow.up.circle.fill" : (verdict == .orange ? "arrow.clockwise.circle.fill" : "arrow.down.circle.fill"))
                .font(.system(size: 26)).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(verdict.title).font(.system(size: 15, weight: .bold))
                Text("\(step.title) · \(step.detail)").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Button { withAnimation { self.verdict = nil } } label: {
                Image(systemName: "xmark").foregroundStyle(.secondary).frame(width: 44, height: 44).tapArea()
            }
                .buttonStyle(.plain)
        }
        .padding(14).glass(color, radius: 20)
    }

    // MARK: Plan

    private var planList: some View {
        let phase = browsingPhase ?? step.phase
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                SmallLabel(title: "0% incline")
                Spacer()
                Text("Current · Phase \(step.phase)").font(.caption.weight(.medium)).foregroundStyle(Theme.blue)
            }.padding(.horizontal, 4)
            Picker("Browse phases", selection: Binding(get: { browsingPhase ?? step.phase },
                                                       set: { browsingPhase = $0 })) {
                ForEach(1...4, id: \.self) { number in
                    Text("Phase \(number)").tag(number)
                }
            }.pickerStyle(.segmented).tint(Theme.blue)
            VStack(alignment: .leading, spacing: 0) {
                Text(RunPlan.phaseNames[phase - 1]).font(.headline)
                    .padding(.horizontal, 8).padding(.top, 16).padding(.bottom, 10)
                ForEach(RunPlan.steps.filter { $0.phase == phase }) { item in
                    stepRow(item)
                }
            }
            .padding(.bottom, 8).padding(.horizontal, 8).glass(radius: 22)
            VStack(alignment: .leading, spacing: 5) {
                Text("Select a step · times exclude stretching").font(.subheadline.weight(.medium))
                Text("Includes a 5 min warm-up at 5 km/h, 5 seconds to get ready before each run interval and a 5 min cool-down at 4.5 km/h.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(.horizontal, 4)
        }.padding(.vertical, 4)
    }

    private func stepRow(_ item: RunStep) -> some View {
        let index = RunPlan.index(of: item.id) ?? 0
        let isCurrent = index == currentIndex
        let done = store.logs.contains { $0.kind == .run && $0.runStepID == item.id }
        return Button { if !isCurrent { choosing = item } } label: {
            HStack(spacing: 12) {
                Image(systemName: isCurrent ? "play.circle.fill" : (done ? "checkmark.circle.fill" : "circle"))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(isCurrent ? Theme.blue : (done ? Theme.success : Color.secondary.opacity(0.5)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? Theme.blue : Color.primary)
                    Text(item.detail).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Text(clockText(item.workout.totalDuration)).font(Theme.numerals(14)).monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 12)
            .background(isCurrent ? Theme.blue.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("run.step." + item.id)
    }
}
