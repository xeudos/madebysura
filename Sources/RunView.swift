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
                    rulesCard
                    planList
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(AmbientBackground(primary: Theme.blue, secondary: Theme.lime))
            .overlay { if verdict == .green { ConfettiBurst(trigger: 0).ignoresSafeArea() } }
            .navigationTitle("Run")
            .confirmationDialog(choosing.map { "Make \"\($0.title)\" your next run?" } ?? "",
                                isPresented: Binding(get: { choosing != nil }, set: { if !$0 { choosing = nil } }),
                                titleVisibility: .visible) {
                Button("Set as next run") {
                    if let choosing { store.runStepID = choosing.id }
                    choosing = nil
                }
                Button("Cancel", role: .cancel) { choosing = nil }
            }
        }
        // Present from the stable navigation root, not the scrolling content.
        .fullScreenCover(item: $activeRun) { launch in
            SessionScreen(workout: launch.workout, cue: store.cue, countdownSeconds: store.countdownSeconds,
                          haptics: store.haptics, awake: store.keepAwake, runStepID: launch.stepID)
        }
    }

    // MARK: Cards

    private var nextRunCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SmallLabel(title: "Next run · phase \(step.phase) of 4")
                Spacer()
                Text("Step \(currentIndex + 1)/\(RunPlan.steps.count)")
                    .font(.system(size: 11, weight: .bold, design: .rounded)).foregroundStyle(Theme.blue)
                    .padding(.horizontal, 9).padding(.vertical, 5).glass(Theme.blue, radius: 12)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(RunPlan.phaseNames[step.phase - 1]).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                Text(step.title).font(.system(size: 32, weight: .semibold, design: .rounded))
                Text(step.detail).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.blue)
            }
            timelineBar(sessionWorkout)
            HStack(spacing: 14) {
                info("Total", minutesText(sessionWorkout.totalDuration))
                info("Running", minutesText(step.workout.workDuration))
                info("Incline", "0%")
            }
            Toggle(isOn: $store.stretchFirst) {
                Label("Start with 10 min stretch", systemImage: "figure.flexibility").font(.system(size: 14, weight: .semibold))
            }.tint(Theme.stretch)
                .accessibilityIdentifier("run.stretchFirst")
            BigButton(title: "Start run", icon: "figure.run", color: Theme.blue) {
                activeRun = RunLaunch(stepID: step.id, workout: sessionWorkout)
            }
            .accessibilityIdentifier("run.start")
        }
        .padding(20).panel(radius: 30, tint: Theme.blue)
    }

    private func info(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            SmallLabel(title: label)
            Text(value).font(Theme.numerals(17, weight: .bold)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The whole run as coloured segments, proportional to time. The stretch is one segment.
    private func timelineBar(_ workout: Workout) -> some View {
        var segments: [(kind: PhaseKind, seconds: Int)] = []
        for phase in workout.phases {
            let kind: PhaseKind = phase.isStretch ? .stretch : phase.kind
            if phase.isStretch, let last = segments.last, last.kind == .stretch {
                segments[segments.count - 1].seconds += phase.duration
            } else {
                segments.append((kind, phase.duration))
            }
        }
        let total = Double(max(1, segments.reduce(0) { $0 + $1.seconds }))
        let spacing: CGFloat = 2
        return GeometryReader { geo in
            let usable = max(0, geo.size.width - spacing * CGFloat(max(0, segments.count - 1)))
            HStack(spacing: spacing) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Capsule().fill(Theme.color(segment.kind))
                        .frame(width: usable * CGFloat(Double(segment.seconds) / total))
                }
            }
            .frame(width: geo.size.width, alignment: .leading)
        }
        .frame(height: 10)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Stop running and walk when", systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.ready)
            Text("• It goes above 2/10\n• It gets clearly worse each interval\n• You start running differently")
                .font(.system(size: 13)).foregroundStyle(.secondary)
            Text("After the run you score it. Your morning score decides the next step: green moves on, orange repeats, red goes one step back.")
                .font(.system(size: 12)).foregroundStyle(.tertiary)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).panel()
    }

    private func morningCard(_ log: SessionLog) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Morning check", systemImage: "sunrise.fill")
                .font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(Theme.ready)
            Text("\(log.title) · \(log.date.formatted(.dateTime.weekday(.wide).hour().minute()))")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            PainScorePicker(title: "On waking", value: $morning.onWaking)
            PainScorePicker(title: "An hour later", value: $morning.hourLater)
            BigButton(title: "Save morning scores", icon: "checkmark", color: Theme.ready) {
                var pain = log.pain ?? PainCheck()
                pain.onWaking = morning.onWaking
                pain.hourLater = morning.hourLater
                withAnimation(.snappy) { verdict = store.updatePain(pain, for: log.id) }
                morning = PainCheck()
            }
            .disabled(morning.onWaking == nil).opacity(morning.onWaking == nil ? 0.45 : 1)
        }
        .padding(18).panel(radius: 28, tint: Theme.ready)
    }

    private func verdictBanner(_ verdict: RunVerdict) -> some View {
        let color: Color = verdict == .green ? Theme.success : (verdict == .orange ? Theme.ready : Theme.red)
        return HStack(spacing: 12) {
            Image(systemName: verdict == .green ? "arrow.up.circle.fill" : (verdict == .orange ? "arrow.clockwise.circle.fill" : "arrow.down.circle.fill"))
                .font(.system(size: 26)).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(verdict.title).font(.system(size: 15, weight: .bold, design: .rounded))
                Text("Next: \(step.title)").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            Spacer()
            Button { withAnimation { self.verdict = nil } } label: {
                Image(systemName: "xmark").foregroundStyle(.secondary).frame(width: 44, height: 44).tapArea()
            }
                .buttonStyle(.plain)
        }
        .padding(16).panel(tint: color)
    }

    // MARK: Plan

    private var planList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SmallLabel(title: "The plan · tap a step to jump to it").padding(.leading, 4).padding(.top, 6)
            ForEach(1...4, id: \.self) { phase in
                VStack(alignment: .leading, spacing: 0) {
                    Text("Phase \(phase) · \(RunPlan.phaseNames[phase - 1])")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
                    ForEach(RunPlan.steps.filter { $0.phase == phase }) { item in
                        stepRow(item)
                    }
                }
                .padding(.bottom, 6)
                .panel()
            }
            Text("Every run: 5 min walk at 5 km/h to warm up, 5 min at 4.5 km/h to cool down. Aim for 2–3 runs a week.")
                .font(.system(size: 11)).foregroundStyle(.tertiary).padding(.horizontal, 4)
        }
    }

    private func stepRow(_ item: RunStep) -> some View {
        let index = RunPlan.index(of: item.id) ?? 0
        let isCurrent = index == currentIndex
        let done = index < currentIndex
        return Button { if !isCurrent { choosing = item } } label: {
            HStack(spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : (isCurrent ? "play.circle.fill" : "circle"))
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(done ? Theme.success : (isCurrent ? Theme.blue : Color.secondary.opacity(0.5)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.system(size: 15, weight: isCurrent ? .bold : .medium))
                        .foregroundStyle(done ? .secondary : .primary)
                    Text(item.detail).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Text(minutesText(item.workout.totalDuration)).font(Theme.numerals(13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(isCurrent ? Theme.blue.opacity(0.12) : Color.clear)
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
