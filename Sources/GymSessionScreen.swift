import SwiftUI

struct GymSessionScreen: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var store: WorkoutStore
    @StateObject private var session: GymSession
    @State private var confirmEnd = false
    @State private var applied: Set<UUID> = []
    @State private var saved = false
    @State private var celebrations: [Celebration]?
    @State private var cheer = "Well done!"
    @State private var confettiTrigger = 0
    @State private var excludedFromLog: Set<UUID> = []
    @State private var stretching: Bool
    private let cue: CueMode
    private let countdownSeconds: Int
    private let haptics: Bool
    private let awake: Bool

    init(title: String, items: [PlannedExercise], gym: GymLocation, getReady: Int, transition: Int,
         cue: CueMode, countdownSeconds: Int, haptics: Bool, awake: Bool, stretchFirst: Bool = false) {
        _session = StateObject(wrappedValue: GymSession(title: title, items: items, gym: gym, getReady: getReady,
            transition: transition, cue: cue, countdownSeconds: countdownSeconds, haptics: haptics, awake: awake))
        _stretching = State(initialValue: stretchFirst)
        self.cue = cue; self.countdownSeconds = countdownSeconds; self.haptics = haptics; self.awake = awake
    }

    private var color: Color {
        switch session.step {
        case .getReady: return Theme.ready
        case .lift: return Theme.work
        case .rest: return Theme.rest
        case .chooseNext: return Theme.accent
        case .done: return Theme.success
        }
    }

    var body: some View {
        if stretching {
            SessionScreen(workout: Workout(name: "Stretch before \(session.title)", loop: [TimerBlock.stretch], rounds: 1),
                          cue: cue, countdownSeconds: countdownSeconds, haptics: haptics, awake: awake,
                          onComplete: { withAnimation(.snappy) { stretching = false } })
        } else {
            gymBody
        }
    }

    private var gymBody: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 680
            ScrollView {
                VStack(spacing: compact ? 14 : 20) {
                    header
                    switch session.step {
                    case .getReady(let item, let set):
                        PhaseLabel(title: "Get ready", color: color)
                        ring(compact: compact, width: geometry.size.width) {
                            countdownLabel(subtitle: session.running ? "Set \(set)" : "Paused")
                        }
                        exerciseCard(item: item, set: set, title: "Up next")
                    case .lift(let item, let set):
                        PhaseLabel(title: "Set \(set) of \(session.items[item].exercise.sets)", color: color)
                        liftView(item: item, set: set, compact: compact)
                    case .rest(let item, let set):
                        PhaseLabel(title: "Rest", color: color)
                        ring(compact: compact, width: geometry.size.width) {
                            countdownLabel(subtitle: session.running ? "Breathe" : "Paused")
                        }
                        repsCard(item: item, set: set)
                        if let next = session.upcoming, next.item == item {
                            exerciseCard(item: next.item, set: next.set, title: next.item == item ? "Next set" : "Next exercise")
                        }
                    case .chooseNext(let after):
                        chooseList(first: after < 0)
                    case .done:
                        summary
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 22).padding(.top, 12).padding(.bottom, 12)
                .frame(minHeight: geometry.size.height)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
                .animation(.snappy, value: session.step)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
        .background(Theme.background)
        .overlay {
            if session.step == .done { ConfettiBurst(trigger: confettiTrigger).ignoresSafeArea() }
        }
        .onChange(of: session.step) { _, step in
            guard step == .done, celebrations == nil, let log = session.log else { return }
            celebrations = Achievements.celebrations(for: log, previous: store.logs, weeklyGoal: store.weeklyGoal)
            cheer = Achievements.cheer(Int(Date().timeIntervalSince1970))
            if store.haptics {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                }
            }
        }
        .interactiveDismissDisabled()
        .onAppear {
            let target = store
            let current = session
            session.onWeightChange = { id, weight, alternative in
                if target.exercise(id) != nil {
                    target.setWeight(weight, for: id, alternative: alternative)
                } else if let picked = current.items.first(where: { $0.exercise.id == id })?.exercise {
                    // Picked in this session, not part of a routine: remember its weight by name.
                    target.remember(picked)
                }
            }
            session.start()
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { session.refresh() } }
        .confirmationDialog("End this session?", isPresented: $confirmEnd, titleVisibility: .visible) {
            if session.doneSets > 0 {
                Button("Finish and review") { session.finishEarly() }
            }
            Button("Discard session", role: .destructive) { close(save: false) }
            Button("Keep going", role: .cancel) {}
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                SmallLabel(title: "Gym · \(session.gym.rawValue)")
                Text(session.title).font(.headline).lineLimit(1)
            }
            Spacer()
            if session.step != .done {
                Text("\(session.doneSets)/\(session.totalSets) sets")
                    .font(.system(size: 12, weight: .bold)).monospacedDigit()
                    .foregroundStyle(.secondary)

            }
            RoundIconButton(icon: "xmark") {
                if session.step == .done { close(save: true) } else { confirmEnd = true }
            }.accessibilityLabel("End session")
        }
    }

    private func ring<Content: View>(compact: Bool, width: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        let size = min(width - 48, compact ? 230 : 280)
        return ProgressRing(progress: session.phaseProgress, color: color, lineWidth: compact ? 9 : 11) { content() }
            .frame(width: size, height: size)
    }

    private func countdownLabel(subtitle: String) -> some View {
        VStack(spacing: 4) {
            Text(clockText(session.remaining))
                .font(Theme.numerals(68, weight: .heavy)).monospacedDigit().tracking(-2)
                .minimumScaleFactor(0.4).lineLimit(1)
                .contentTransition(.numericText(countsDown: true))
            Text(subtitle).font(.subheadline.weight(.medium)).foregroundStyle(color)
        }.padding(26)
    }

    private func weightControl(item: Int, large: Bool) -> some View {
        let step = session.items[item].exercise.increment
        return HStack(spacing: large ? 18 : 12) {
            RoundIconButton(icon: "minus", size: large ? 56 : 40) { session.changeWeight(item, by: -step) }
                .accessibilityLabel("Lower weight by \(formatKg(step)) kilo")
            Text(session.weightText(item))
                .font(Theme.numerals(large ? 40 : 24, weight: .heavy)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5).frame(maxWidth: .infinity)
                .contentTransition(.numericText())
                .animation(.snappy, value: session.weight(item))
            RoundIconButton(icon: "plus", size: large ? 56 : 40) { session.changeWeight(item, by: step) }
                .accessibilityLabel("Raise weight by \(formatKg(step)) kilo")
        }
    }

    /// Pick the next exercise from the rest of the session, in training order.
    private func chooseList(first: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if !first {
                    let done = session.logs.filter { !$0.sets.isEmpty }.count
                    Label("Nice! \(done) of \(session.items.count) exercises done", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.medium)).foregroundStyle(Theme.success)
                        .padding(.bottom, 4)
                }
                Text(first ? "Choose first exercise" : "Choose next exercise")
                    .font(.system(size: 22, weight: .semibold))
                Text("Hold an exercise to change it.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.bottom, 4)
            ForEach(session.remainingChoices, id: \.self) { index in
                Button { session.chooseNext(index) } label: {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(session.name(index)).font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(.primary).multilineTextAlignment(.leading)
                            Text("\(session.items[index].exercise.sets) × \(session.items[index].exercise.reps) · \(session.weightText(index))")
                                .font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right").font(.footnote)
                            .foregroundStyle(Theme.accent)
                    }

                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14).glass(radius: 20)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .changeExercise(group: session.items[index].exercise.group ?? ExerciseLibrary.group(of: session.name(index)),
                                        excluding: session.namesInSession) { template in
                        session.replaceExercise(at: index, with: ExerciseLibrary.fresh(template, remembered: store.remembered))
                    }
                .accessibilityIdentifier("gym.choose.\(index)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Do another exercise from this session first.
    private func switchMenu(item: Int) -> some View {
        Menu {
            ForEach(session.switchOptions(for: item), id: \.self) { index in
                Button("\(session.name(index)) · \(session.weightText(index))") { session.switchTo(index, from: item) }
            }
        } label: {
            Label("Switch exercise", systemImage: "arrow.triangle.swap")
                .font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44).tapArea()
        }
    }

    private func exerciseCard(item: Int, set: Int, title: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SmallLabel(title: title)
                Spacer()
                Text("Set \(set) of \(session.items[item].exercise.sets) · \(session.items[item].exercise.reps) reps")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                if session.items[item].isRehab {
                    Image(systemName: "cross.case").foregroundStyle(Theme.rest)
                }
                Text(session.name(item)).font(.system(size: 22, weight: .bold)).lineLimit(2)
            }
            weightControl(item: item, large: false)
            if item < session.items.count, !session.switchOptions(for: item).isEmpty { switchMenu(item: item) }
        }
        .padding(16).glass(radius: 22)
    }

    private func liftView(item: Int, set: Int, compact: Bool) -> some View {
        let exercise = session.items[item].exercise
        return VStack(spacing: compact ? 14 : 20) {
            VStack(spacing: 6) {
                if session.items[item].isRehab {
                    Label("Rehab", systemImage: "cross.case").font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.rest)
                }
                Text(session.name(item))
                    .font(.system(size: compact ? 30 : 36, weight: .semibold))
                    .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.6)
                Text(session.items[item].isRehab && (exercise.name.contains("inversion") || exercise.name.contains("Single-leg")) ? "\(exercise.reps) per side" : "\(exercise.reps) reps").font(Theme.numerals(compact ? 52 : 64, weight: .heavy))
                    .foregroundStyle(color)
                Text("Keep 1–2 reps in reserve").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            }
            .padding(.top, compact ? 4 : 18)
            weightControl(item: item, large: true)
                .padding(12).glass(radius: 22)
            HStack(spacing: 16) {
                Label(clockText(session.liftSeconds), systemImage: "stopwatch")
                    .font(Theme.numerals(15, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
            }
            if !session.switchOptions(for: item).isEmpty { switchMenu(item: item) }
            setDots(item: item, current: set)
        }
    }

    private func setDots(item: Int, current: Int) -> some View {
        HStack(spacing: 8) {
            ForEach(1...max(1, session.items[item].exercise.sets), id: \.self) { index in
                Capsule().fill(index < current ? color : (index == current ? color.opacity(0.55) : Theme.elevated))
                    .frame(width: index == current ? 30 : 18, height: 8)
            }
        }
    }

    private func repsCard(item: Int, set: Int) -> some View {
        let reps = session.reps(item: item, set: set) ?? session.items[item].exercise.reps
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                SmallLabel(title: "Reps done")
                Text("\(session.logs[item].name) · set \(set)").font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            RoundIconButton(icon: "minus", size: 36) { session.setReps(reps - 1, item: item, set: set) }
            Text("\(reps)").font(Theme.numerals(26, weight: .heavy)).monospacedDigit().frame(minWidth: 40)
            RoundIconButton(icon: "plus", size: 36) { session.setReps(reps + 1, item: item, set: set) }
        }
        .padding(.vertical, 8)
    }

    // MARK: Summary

    private var summary: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 64)).foregroundStyle(Theme.success)
                .symbolEffect(.bounce, value: session.step)
                .padding(.top, 10)
            Text(cheer).font(.system(size: 28, weight: .semibold))
                .multilineTextAlignment(.center)
            Text("Session complete").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary)
            if let celebrations, !celebrations.isEmpty {
                CelebrationCards(celebrations: celebrations)
            }
            HStack(spacing: 10) {
                stat(minutesText(session.log?.duration ?? session.elapsedTotal), "Time")
                stat("\(session.doneSets)", "Sets")
                stat("\(Int((session.log?.volume ?? 0).rounded())) kg", "Volume")
            }
            let suggestions = session.suggestions
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Label("Time to go heavier", systemImage: "arrow.up.circle.fill")
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.success)
                    ForEach(suggestions) { suggestion in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(suggestion.name).font(.subheadline.weight(.medium))
                                Text("\(suggestion.reps) reps on the last set → \(suggestion.kind.format(suggestion.to)) next time")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if applied.contains(suggestion.id) {
                                Image(systemName: "checkmark").foregroundStyle(Theme.success)
                            } else {
                                Button("Apply") {
                                    store.apply(suggestion)
                                    applied.insert(suggestion.id)
                                }
                                .font(.system(size: 13, weight: .bold)).buttonStyle(.borderedProminent).tint(Theme.success)
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(14).glass(radius: 22)
            }
            VStack(alignment: .leading, spacing: 14) {
                SmallLabel(title: "Tap to (de)select · hold a name to change it · +/− fixes the weight")
                ForEach(Array(session.logs.enumerated()), id: \.offset) { index, entry in
                    if !entry.sets.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Button {
                                    if excludedFromLog.contains(entry.exerciseID) { excludedFromLog.remove(entry.exerciseID) }
                                    else { excludedFromLog.insert(entry.exerciseID) }
                                } label: {
                                    Label(entry.name, systemImage: excludedFromLog.contains(entry.exerciseID) ? "circle" : "checkmark.circle.fill")
                                        .font(.subheadline.weight(.medium))
                                        .padding(.vertical, 6).tapArea()
                                }.buttonStyle(.plain)
                                .changeExercise(group: ExerciseLibrary.group(of: entry.name),
                                                        excluding: Set(session.logs.map { $0.name.lowercased() })) { template in
                                        session.renameLog(index, to: template)
                                    }
                                Spacer()
                                HStack(spacing: 8) {
                                    RoundIconButton(icon: "minus", size: 30) {
                                        session.adjustLoggedWeight(index, by: -session.items[index].exercise.increment)
                                    }.accessibilityLabel("Lower \(entry.name) weight")
                                    Text(entry.kind.format(entry.topWeight))
                                        .font(Theme.numerals(15)).monospacedDigit()
                                        .frame(minWidth: 70).lineLimit(1).minimumScaleFactor(0.6)
                                    RoundIconButton(icon: "plus", size: 30) {
                                        session.adjustLoggedWeight(index, by: session.items[index].exercise.increment)
                                    }.accessibilityLabel("Raise \(entry.name) weight")
                                }
                            }
                            HStack(spacing: 8) {
                                ForEach(Array(entry.sets.enumerated()), id: \.offset) { setIndex, set in
                                    Menu {
                                        ForEach((0...30).reversed(), id: \.self) { value in
                                            Button("\(value) reps") { session.setReps(value, item: index, set: setIndex + 1) }
                                        }
                                    } label: {
                                        Text("\(set.reps)").font(Theme.numerals(15, weight: .bold)).monospacedDigit()
                                            .frame(width: 42, height: 32)
                                            .frame(minHeight: 44).tapArea()
                                    }
                                }
                            }
                        }
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(14).glass(radius: 22)
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 6) {
            SmallLabel(title: label)
            Text(value).font(Theme.numerals(19, weight: .bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth: .infinity).padding(.vertical, 6)
    }

    // MARK: Controls

    private var isResting: Bool {
        if case .rest = session.step { return true }
        return false
    }

    private var controls: some View {
        VStack(spacing: 10) {
            switch session.step {
            case .lift:
                HStack(spacing: 12) {
                    BigButton(title: "Set done", icon: "checkmark") { session.finishSet() }
                        .disabled(!session.running)
                        .accessibilityIdentifier("gym.setDone")
                    SecondaryButton(title: session.running ? "Pause" : "Resume") { session.toggle() }
                }
            case .getReady, .rest:
                if isResting {
                    Button { session.extendRest(by: 30) } label: {
                        Label("+30 s rest", systemImage: "plus.circle")
                            .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            .padding(.horizontal, 24).frame(minHeight: 44).tapArea()
                    }.buttonStyle(.plain)
                }
                HStack(spacing: 12) {
                    BigButton(title: session.running ? "Pause" : "Resume",
                              icon: session.running ? "pause.fill" : "play.fill", color: color) { session.toggle() }
                    SecondaryButton(title: "Skip") { session.skip() }
                        .accessibilityIdentifier("gym.skip")
                }
            case .chooseNext:
                SecondaryButton(title: "Finish and review", width: nil) { session.finishEarly() }
            case .done:
                BigButton(title: "Save to log", icon: "square.and.arrow.down") { close(save: true) }
            }
        }
        .frame(maxWidth: 620).frame(maxWidth: .infinity)
        .padding(.horizontal, 22).padding(.top, 8).padding(.bottom, 12).background(.regularMaterial)
    }

    private func close(save: Bool) {
        if save, !saved, var log = session.log, !log.exercises.isEmpty {
            saved = true
            log.exercises = session.logs.filter { !$0.sets.isEmpty && !excludedFromLog.contains($0.exerciseID) }
            if !log.exercises.isEmpty { store.add(log) }
        }
        session.end()
        dismiss()
    }
}

