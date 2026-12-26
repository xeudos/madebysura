import SwiftUI

struct SessionScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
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
    private let logCardio: Bool
    /// When set, the screen hands over instead of showing "Session complete" (e.g. stretch before the gym).
    private let onComplete: (() -> Void)?

    init(workout: Workout, cue: CueMode, countdownSeconds: Int, haptics: Bool, awake: Bool,
         runStepID: String? = nil, logCardio: Bool = false, onComplete: (() -> Void)? = nil) {
        _session = StateObject(wrappedValue: WorkoutSession(workout: workout, cue: cue,
            countdownSeconds: countdownSeconds, haptics: haptics, awake: awake))
        self.runStepID = runStepID
        self.logCardio = logCardio
        self.onComplete = onComplete
    }
    private var kind: PhaseKind { session.phase?.kind ?? .prepare }
    private var runningSoon: Bool {
        session.phase?.runWalk == true && session.nextPhase?.kind == .work &&
        session.snapshot.remaining <= 5 && !session.finished
    }
    private var color: Color { session.finished ? Theme.success : Theme.color(runningSoon ? .prepare : kind) }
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
                        PhaseLabel(title: "Exercise", color: color)
                        Text(session.phase?.name ?? "Exercise").font(.largeTitle.bold())
                        Text("8 reps · Tap Exercise done when finished").foregroundStyle(.secondary)
                    } else {
                        PhaseLabel(title: runningSoon ? "Get ready" : kind.title, color: color)
                        ProgressRing(progress: session.snapshot.phaseProgress, color: color, lineWidth: compact ? 9 : 11) {
                            VStack(spacing: 4) {
                                Text(clockText(session.snapshot.remaining))
                                    .font(Theme.numerals(compact ? 72 : 88, weight: .heavy))
                                    .tracking(-3).monospacedDigit().minimumScaleFactor(0.4).lineLimit(1)
                                    .contentTransition(.numericText(countsDown: true))
                                    .accessibilityLabel("\(session.snapshot.remaining) seconds remaining")
                                if let subtitle {
                                    Text(subtitle).font(.body.weight(.medium))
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
                            metric(clockText(session.snapshot.totalRemaining - session.phases.dropFirst(session.snapshot.index).filter { $0.exerciseID != nil }.count), label: "Time left")
                        }
                        SwiftUI.ProgressView(value: session.snapshot.progress).tint(color)
                            .padding(.horizontal, 4)
                        if let next = session.nextPhase {
                            nextInterval(next)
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
        .background(Theme.background)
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
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.lockVisibility(background: false); session.refresh() }
            if phase == .background { session.lockVisibility(background: true) }
        }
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
                Text(session.workout.name.isEmpty ? "My intervals" : session.workout.name)
                    .font(.headline).lineLimit(1)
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
        Text(cheer).font(.system(size: 30, weight: .semibold)).multilineTextAlignment(.center)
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
            }.frame(maxWidth: .infinity, alignment: .leading).dividedRow()
        }
        if session.workout.trackPain {
            VStack(alignment: .leading, spacing: 16) {
                SmallLabel(title: "How did it feel? (0–10)")
                PainScorePicker(title: "Last interval", value: $pain.lastInterval)
                PainScorePicker(title: "Right after", value: $pain.rightAfter)
                Text("Add your morning scores later in the Log tab.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(16).glass(radius: 22)
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            if session.finished {
                BigButton(title: session.workout.trackPain || !session.completedExercises.isEmpty ? "Save and close" : "Done", icon: "checkmark") { close() }
            } else if session.waitingForExercise {
                HStack(spacing: 12) {
                    BigButton(title: "Exercise done", icon: "checkmark") { session.finishExercise() }
                    SecondaryButton(title: "Skip") { session.requestSkip() }
                }
            } else if !session.preparing {
                if session.inStretch {
                    Button { session.skipStretch() } label: {
                        Label(onComplete == nil ? "Skip stretch" : "Skip stretch, start workout", systemImage: "forward.fill")
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.stretch)
                            .padding(.horizontal, 16).frame(minHeight: 44).tapArea()
                    }.buttonStyle(PressStyle()).accessibilityIdentifier("session.skipStretch")
                } else {
                    Button { session.restartInterval() } label: {
                        Label("Restart interval", systemImage: "arrow.counterclockwise")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            .padding(.horizontal, 24).frame(minHeight: 44).tapArea()
                    }.buttonStyle(.plain).accessibilityIdentifier("session.restart")
                }
                HStack(spacing: 12) {
                    BigButton(title: session.running ? "Pause" : "Resume",
                              icon: session.running ? "pause.fill" : "play.fill", color: color) {
                        session.toggle()
                    }.accessibilityIdentifier("session.primary")
                    SecondaryButton(title: "Skip") { session.requestSkip() }
                        .accessibilityLabel("Skip interval")
                        .accessibilityHint("Goes straight to the next interval.")
                        .accessibilityIdentifier("session.skip")
                }
            }
        }
        .frame(maxWidth: 620).frame(maxWidth: .infinity)
        .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 12).background(.regularMaterial)
    }
    private func nextInterval(_ next: WorkoutPhase) -> some View {
        let duration = next.exerciseID == nil ? clockText(next.duration) : "Untimed"
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            HStack(spacing: 12) {
                ActivityMark(icon: Theme.icon(next.kind), tint: Theme.color(next.kind))
                VStack(alignment: .leading, spacing: 2) {
                    SmallLabel(title: "Next")
                    Text(next.name).font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            Text(duration).font(.body.monospacedDigit()).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.65).layoutPriority(1)
        }.padding(14).glass(radius: 21)
    }

    private func metric(_ value: String, label: String) -> some View {
        VStack(spacing: 6) {
            SmallLabel(title: label)
            Text(value).font(Theme.numerals(22, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth: .infinity).padding(.vertical, 6)
    }
    private func close() {
        if session.finished && session.workout.trackPain && !logged {
            logged = true
            store.add(SessionLog(date: Date(), kind: .run, title: session.workout.name,
                                 duration: Int(session.actualSeconds.rounded()), pain: pain, runStepID: runStepID))
        }
        if session.finished && !logged {
            let exercises = session.completedExercises.filter { !excludedExercises.contains($0.exerciseID) }
            if !exercises.isEmpty || (logCardio && session.actualSeconds >= 1) {
                logged = true
                store.add(SessionLog(date: Date(), kind: .timer, title: session.workout.name,
                                     duration: Int(session.actualSeconds.rounded()), exercises: exercises))
            }
        }
        session.end()
        dismiss()
    }
}

