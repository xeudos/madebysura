import SwiftUI

struct SessionScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: WorkoutStore
    @StateObject private var session: WorkoutSession
    @State private var confirmEnd = false
    @State private var pain = PainCheck()
    @State private var logged = false
    @State private var completed = false
    @State private var cheer = "Well done!"
    @State private var celebrations: [Celebration] = []
    @State private var excludedExercises: Set<UUID> = []
    private let runStepID: String?
    /// When set, the screen hands over instead of showing "Session complete" (e.g. stretch before the gym).
    private let onComplete: (() -> Void)?

    init(workout: Workout, cue: CueMode, countdownSeconds: Int, haptics: Bool, awake: Bool,
         runStepID: String? = nil, onComplete: (() -> Void)? = nil) {
        _session = StateObject(wrappedValue: WorkoutSession(workout: workout, cue: cue,
            countdownSeconds: countdownSeconds, haptics: haptics, awake: awake))
        self.runStepID = runStepID
        self.onComplete = onComplete
    }
    private var kind: PhaseKind { session.phase?.kind ?? .prepare }
    private var color: Color { session.finished ? Theme.success : Theme.color(kind) }
    private var subtitle: String? {
        if !session.running && !session.preparing && !session.finished { return "Paused" }
        guard let phase = session.phase, phase.name != phase.kind.title else { return nil }
        return phase.name
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 680
            ScrollView {
                VStack(spacing: compact ? 16 : 22) {
                    header
                    if session.preparing {
                        Spacer(minLength: 60)
                        SwiftUI.ProgressView().tint(Theme.accent).scaleEffect(1.4).padding(40)
                        Text("Preparing your timer…").font(.subheadline).foregroundStyle(.secondary)
                    } else if session.finished {
                        finishedView
                    } else if session.waitingForExercise {
                        PhasePill(title: "Exercise", color: color, icon: "dumbbell")
                        Text(session.phase?.name ?? "Exercise").font(.largeTitle.bold())
                        Text("8 reps · Tap Exercise done when finished").foregroundStyle(.secondary)
                    } else {
                        PhasePill(title: kind.title, color: color, icon: Theme.icon(kind))
                        ProgressRing(progress: session.snapshot.phaseProgress, color: color, lineWidth: compact ? 12 : 16) {
                            VStack(spacing: 4) {
                                Text(clockText(session.snapshot.remaining))
                                    .font(Theme.numerals(compact ? 72 : 88, weight: .heavy))
                                    .tracking(-3).monospacedDigit().minimumScaleFactor(0.4).lineLimit(1)
                                    .contentTransition(.numericText(countsDown: true))
                                    .accessibilityLabel("\(session.snapshot.remaining) seconds remaining")
                                if let subtitle {
                                    Text(subtitle).font(.system(size: 16, weight: .semibold, design: .rounded))
                                        .foregroundStyle(subtitle == "Paused" ? AnyShapeStyle(.secondary) : AnyShapeStyle(color))
                                        .multilineTextAlignment(.center).lineLimit(2).padding(.horizontal, 30)
                                }
                            }.padding(30)
                        }
                        .frame(width: min(geometry.size.width - 48, compact ? 270 : 320),
                               height: min(geometry.size.width - 48, compact ? 270 : 320))
                        .padding(.vertical, 4)

                        HStack(spacing: 10) {
                            if session.inStretch {
                                metric("\(session.phases.prefix(session.snapshot.index + 1).filter { $0.kind == .stretch }.count)/\(session.phases.filter { $0.kind == .stretch }.count)", label: "Stretch")
                            } else {
                                metric("\(min(session.workout.rounds, max(1, session.phase?.round ?? 1)))/\(session.workout.rounds)", label: "Round")
                            }
                            metric(clockText(session.snapshot.totalRemaining - session.phases.dropFirst(session.snapshot.index).filter { $0.exerciseID != nil }.count), label: "Timed left")
                        }
                        SwiftUI.ProgressView(value: session.snapshot.progress).tint(color)
                            .padding(.horizontal, 4)
                        if let next = session.nextPhase {
                            HStack(spacing: 12) {
                                Image(systemName: Theme.icon(next.kind)).font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(Theme.color(next.kind)).frame(width: 34, height: 34)
                                    .background(Theme.color(next.kind).opacity(0.14), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    SmallLabel(title: "Next")
                                    Text(next.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                                }
                                Spacer()
                                Text(next.exerciseID == nil ? clockText(next.duration) : "Untimed").font(Theme.numerals(16, weight: .semibold))
                                    .monospacedDigit().foregroundStyle(.secondary)
                            }.padding(14).panel(radius: 20)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 12)
                .frame(minHeight: geometry.size.height)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
        }
        // Controls live outside the scroll content, so text, errors and display size cannot push them off screen.
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
        .background(PhaseBackdrop(color: session.preparing ? Theme.accent : color))
        .overlay {
            if session.finished && onComplete == nil { ConfettiBurst(trigger: 0).ignoresSafeArea() }
        }
        .onChange(of: session.finished) { _, finished in
            guard finished, onComplete == nil else { return }
            cheer = Achievements.cheer(Int(Date().timeIntervalSince1970))
            if session.workout.trackPain {
                let run = SessionLog(date: Date(), kind: .run, title: session.workout.name,
                                     duration: Int(session.actualSeconds.rounded()))
                celebrations = Achievements.celebrations(for: run, previous: store.logs, weeklyGoal: store.weeklyGoal)
            }
        }
        .interactiveDismissDisabled()
        .task { await session.start() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { session.refresh() } }
        .onChange(of: session.finished) { _, finished in
            guard finished, let onComplete, !completed else { return }
            completed = true
            session.end()
            onComplete()
        }
        .confirmationDialog("End this workout?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End workout", role: .destructive) { close() }
            Button("Keep going", role: .cancel) {}
        }
        .alert("Audio unavailable", isPresented: Binding(
            get: { session.error != nil }, set: { if !$0 { session.error = nil } }
        )) {
            Button("Continue") { session.error = nil }
        } message: { Text(session.error ?? "") }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                SmallLabel(title: "Interval")
                Text(session.workout.name.isEmpty ? "My intervals" : session.workout.name)
                    .font(.system(size: 17, weight: .bold, design: .rounded)).lineLimit(1)
            }
            Spacer()
            RoundIconButton(icon: "xmark") {
                if session.finished { close() } else { confirmEnd = true }
            }.accessibilityLabel("End workout").disabled(session.preparing)
        }
    }

    @ViewBuilder private var finishedView: some View {
        Spacer(minLength: 20)
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 72, weight: .regular)).foregroundStyle(Theme.success)
            .symbolEffect(.bounce, value: session.finished)
        Text(cheer).font(.system(size: 30, weight: .semibold, design: .rounded)).multilineTextAlignment(.center)
        Text("Session complete").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
        if !celebrations.isEmpty { CelebrationCards(celebrations: celebrations) }
        Text(clockText(Int(session.actualSeconds.rounded())))
            .font(Theme.numerals(60, weight: .heavy)).monospacedDigit()
        Text("Time trained").font(.subheadline).foregroundStyle(.secondary)
        if !session.completedExercises.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SmallLabel(title: "Select exercises to save")
                ForEach(session.completedExercises) { entry in
                    Button {
                        if excludedExercises.contains(entry.exerciseID) { excludedExercises.remove(entry.exerciseID) }
                        else { excludedExercises.insert(entry.exerciseID) }
                    } label: {
                        Label("\(entry.name) · \(entry.sets.count) × 8",
                              systemImage: excludedExercises.contains(entry.exerciseID) ? "circle" : "checkmark.circle.fill")
                            .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).tapArea()
                    }.buttonStyle(.plain)
                }
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).panel()
        }
        if session.workout.trackPain {
            VStack(alignment: .leading, spacing: 16) {
                SmallLabel(title: "How did it feel? (0–10)")
                PainScorePicker(title: "Last interval", value: $pain.lastInterval)
                PainScorePicker(title: "Right after", value: $pain.rightAfter)
                Text("Add your morning scores later in the Log tab.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(18).panel()
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if session.finished {
                BigButton(title: session.workout.trackPain || !session.completedExercises.isEmpty ? "Save and close" : "Done", icon: "checkmark",
                          color: Theme.success) { close() }
            } else if session.waitingForExercise {
                HStack(spacing: 12) {
                    BigButton(title: "Exercise done", icon: "checkmark", color: color) { session.finishExercise() }
                    GlassButton(title: "Skip", icon: "forward.end.fill") { session.requestSkip() }
                }
            } else if !session.preparing {
                if session.inStretch {
                    Button { session.skipStretch() } label: {
                        Label(onComplete == nil ? "Skip stretch" : "Skip stretch, start workout", systemImage: "forward.fill")
                            .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.stretch)
                            .padding(.horizontal, 16).frame(minHeight: 38).glass(Theme.stretch, radius: 19)
                    }.buttonStyle(PressStyle()).accessibilityIdentifier("session.skipStretch")
                } else {
                    Button { session.restartInterval() } label: {
                        Label("Restart interval", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 14, weight: .semibold)).foregroundStyle(.secondary)
                            .padding(.horizontal, 24).frame(minHeight: 44).tapArea()
                    }.buttonStyle(.plain).accessibilityIdentifier("session.restart")
                }
                HStack(spacing: 12) {
                    BigButton(title: session.running ? "Pause" : "Resume",
                              icon: session.running ? "pause.fill" : "play.fill", color: color) {
                        session.toggle()
                    }.accessibilityIdentifier("session.primary")
                    GlassButton(title: "Skip", icon: "forward.end.fill") { session.requestSkip() }
                        .accessibilityLabel("Skip interval")
                        .accessibilityHint("Goes straight to the next interval.")
                        .accessibilityIdentifier("session.skip")
                }
            }
        }
        .frame(maxWidth: 620).frame(maxWidth: .infinity)
        .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 12)
    }
    private func metric(_ value: String, label: String) -> some View {
        VStack(spacing: 6) {
            SmallLabel(title: label)
            Text(value).font(Theme.numerals(22, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth: .infinity).padding(.vertical, 13).panel(radius: 20)
    }
    private func close() {
        if session.finished && session.workout.trackPain && !logged {
            logged = true
            store.add(SessionLog(date: Date(), kind: .run, title: session.workout.name,
                                 duration: Int(session.actualSeconds.rounded()), pain: pain, runStepID: runStepID))
        }
        if session.finished && !logged {
            let exercises = session.completedExercises.filter { !excludedExercises.contains($0.exerciseID) }
            if !exercises.isEmpty {
                logged = true
                store.add(SessionLog(date: Date(), kind: .timer, title: session.workout.name,
                                     duration: Int(session.actualSeconds.rounded()), exercises: exercises))
            }
        }
        session.end()
        dismiss()
    }
}

