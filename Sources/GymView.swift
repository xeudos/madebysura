import SwiftUI

struct GymView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var showClimb = false
    @State private var showRehab = false

    private var rehab: [PlannedExercise] {
        let names = ["Ankle inversion (cable)", "Single-leg squat"]
        let exercises = store.routines.first(where: { $0.name == "A · Legs" })?.rehab ?? Routine.ankleRehab
        return names.compactMap { name in
            exercises.first(where: { $0.name == name }).map { PlannedExercise(exercise: $0, isRehab: true) }
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    WeekSummary().padding(.vertical, 16)
                    HStack {
                        Text("Routines").font(.headline)
                        Spacer()
                        Picker("Gym", selection: $store.gym) {
                            ForEach(GymLocation.allCases) { Text($0.rawValue).tag($0) }
                        }.pickerStyle(.menu).accessibilityLabel("Gym location")
                    }.frame(minHeight: 48)
                    Divider()
                    ForEach(store.routines) { routine in
                        NavigationLink(value: routine.id) { card(routine) }
                            .buttonStyle(PressStyle())
                            .contextMenu {
                                Button(role: .destructive) {
                                    store.routines.removeAll { $0.id == routine.id }
                                } label: { Label("Delete routine", systemImage: "trash") }
                            }
                    }
                    VStack(spacing: 0) {
                        quickAction("Log bouldering", "figure.climbing") { showClimb = true }
                        if !rehab.isEmpty {
                            quickAction("Ankle rehab", "figure.strengthtraining.functional") { showRehab = true }
                        }
                    }.padding(.top, 16)
                }
                .padding(.horizontal, Theme.gutter).padding(.vertical, 12)
                .frame(maxWidth: 620).frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Gym").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.routines.append(Routine(name: "New routine", subtitle: "Your exercises",
                                                      exercises: [Exercise(name: "New exercise", weight: 20)]))
                    } label: { Label("New routine", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showClimb) {
                BoulderingSheet().presentationDetents([.medium, .large])
            }
            .fullScreenCover(isPresented: $showRehab) {
                GymSessionScreen(title: "Ankle rehab", items: rehab, gym: store.gym, getReady: 5,
                                 transition: 60, cue: store.cue, countdownSeconds: store.countdownSeconds,
                                 haptics: store.haptics, awake: store.keepAwake)
            }
            .navigationDestination(for: UUID.self) { id in RoutineDetailView(routineID: id) }
        }
    }

    private func quickAction(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.body.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading).tapArea()
        }.buttonStyle(PressStyle()).foregroundStyle(Theme.accent).accessibilityLabel(Text(title))
    }

    private func lastDone(_ routine: Routine) -> Date? {
        store.logs.first { $0.kind == .gym && $0.title == routine.name }?.date
    }

    private func card(_ routine: Routine) -> some View {
        let items = routine.exercises.map { PlannedExercise(exercise: $0) }
        let estimate = GymPlan.estimate(items, getReady: store.gymGetReady, transition: routine.transition)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(routine.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                Text("\(routine.exercises.count) exercises · \(routine.subtitle)")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 5) {
                Text(minutesText(estimate)).font(.subheadline.monospacedDigit()).foregroundStyle(.primary)
                if let date = lastDone(routine) {
                    Text(date, format: .relative(presentation: .named)).font(.caption).foregroundStyle(.secondary)
                }
            }.layoutPriority(1)
            Image(systemName: "chevron.right").font(.caption.weight(.medium)).foregroundStyle(.tertiary)
        }
        .dividedRow()
    }
}

// MARK: - Routine detail

struct RoutineDetailView: View {
    let routineID: UUID
    @EnvironmentObject private var store: WorkoutStore
    @State private var selected: Set<UUID> = []
    @State private var selectedRehab: Set<UUID> = []
    @State private var didLoad = false
    @State private var showLibrary = false
    @State private var addCustom = false
    @State private var editing: EditTarget?
    @State private var showSession = false
    /// Last time a row was slid sideways; taps right after a slide are ignored.
    @State private var lastSlide = Date.distantPast

    private struct EditTarget: Identifiable {
        let id: UUID
        let isRehab: Bool
    }

    private var index: Int? { store.routines.firstIndex { $0.id == routineID } }
    private var routine: Routine? { index.map { store.routines[$0] } }

    private var plan: [PlannedExercise] {
        guard let routine else { return [] }
        return routine.exercises.filter { selected.contains($0.id) }.map { PlannedExercise(exercise: $0) }
            + routine.rehab.filter { selectedRehab.contains($0.id) }.map { PlannedExercise(exercise: $0, isRehab: true) }
    }
    private var count: Binding<Int> {
        Binding(get: { routine?.exercises.filter { selected.contains($0.id) }.count ?? 0 }, set: { value in
            guard let routine else { return }
            selected = Set(routine.exercises.prefix(max(0, value)).map(\.id))
        })
    }

    var body: some View {
        Group {
            if let routine, let index {
                content(routine, index: index)
            } else {
                ContentUnavailableView("Routine not found", systemImage: "dumbbell")
            }
        }
        .background(Theme.background)
        .onAppear {
            guard !didLoad, let routine else { return }
            didLoad = true
            selected = Set(routine.exercises.map(\.id))
        }
    }

    private func content(_ routine: Routine, index: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                planCard(routine, index: index)
                HStack {
                    SmallLabel(title: "Exercises")
                    Spacer()
                    Label("Slide right to shuffle", systemImage: "shuffle")
                        .font(.caption).foregroundStyle(.tertiary)
                }.padding(.horizontal, 4)
                VStack(spacing: 10) {
                    ForEach(routine.exercises) { exercise in
                        SlideToShuffle(enabled: exercise.group != nil, lastSlide: $lastSlide) {
                            shuffle(exercise)
                        } content: {
                            row(exercise, isRehab: false)
                        }
                        .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .opacity))
                    }
                    libraryMenu(index: index)
                }
                .animation(.snappy, value: routine.exercises.map(\.id))
                HStack {
                    SmallLabel(title: "Rehab · separate")
                    Spacer()
                    Text("Tap to include").font(.caption).foregroundStyle(.tertiary)
                }.padding(.horizontal, 4).padding(.top, 6)
                VStack(spacing: 10) {
                    ForEach(routine.rehab) { exercise in
                        row(exercise, isRehab: true)
                    }
                    addButton(title: "Add rehab exercise") {
                        store.routines[index].rehab.append(Exercise(name: "Rehab exercise", weight: 0, sets: 2, reps: 8, rest: 45))
                    }
                }
            }
            .padding(.horizontal, Theme.gutter).padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
        }
        .navigationTitle(routine.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BigButton(title: plan.isEmpty ? "Pick an exercise" : "Start · \(plan.count) exercises", icon: "play.fill") {
                showSession = true
            }
            .disabled(plan.isEmpty)
            .accessibilityIdentifier("gym.start")
            .padding(.horizontal, Theme.gutter).padding(.top, 10).padding(.bottom, 12)
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
            .background(Theme.background)
            .contentShape(Rectangle())
        }
        .sheet(item: $editing) { target in
            ExerciseEditSheet(routineID: routineID, exerciseID: target.id, isRehab: target.isRehab)
        }
        .fullScreenCover(isPresented: $showSession) {
            GymSessionScreen(title: routine.name, items: plan, gym: store.gym, getReady: store.gymGetReady,
                             transition: routine.transition, cue: store.cue, countdownSeconds: store.countdownSeconds,
                             haptics: store.haptics, awake: store.keepAwake, stretchFirst: store.stretchFirst)
        }
    }

    private func planCard(_ routine: Routine, index: Int) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(store.gym.rawValue)
                Spacer()
                Text("≈ \(minutesText(GymPlan.estimate(plan, getReady: store.gymGetReady, transition: routine.transition)))")
                    .monospacedDigit().contentTransition(.numericText())
            }.font(.subheadline).foregroundStyle(.secondary)
            if !routine.exercises.isEmpty {
                Stepper("Exercises · \(count.wrappedValue) of \(routine.exercises.count)",
                        onIncrement: { count.wrappedValue = min(routine.exercises.count, count.wrappedValue + 1) },
                        onDecrement: { count.wrappedValue = max(1, count.wrappedValue - 1) })
            }
            Stepper("Between exercises · \(clockText(routine.transition))",
                    onIncrement: { store.routines[index].transition = min(600, routine.transition + 15) },
                    onDecrement: { store.routines[index].transition = max(30, routine.transition - 15) })
            Toggle("Stretch first · 10 min", isOn: $store.stretchFirst)
        }.padding(.vertical, 8)
    }

    private func isOn(_ exercise: Exercise, rehab: Bool) -> Bool {
        rehab ? selectedRehab.contains(exercise.id) : selected.contains(exercise.id)
    }

    private func row(_ exercise: Exercise, isRehab: Bool) -> some View {
        let on = isOn(exercise, rehab: isRehab)
        let tint = Theme.accent
        return HStack(spacing: 4) {
            Button {
                if isRehab {
                    if on { selectedRehab.remove(exercise.id) } else { selectedRehab.insert(exercise.id) }
                } else {
                    if on { selected.remove(exercise.id) } else { selected.insert(exercise.id) }
                }
            } label: {
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(on ? AnyShapeStyle(tint) : AnyShapeStyle(.tertiary))
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel(on ? "Remove \(exercise.name)" : "Add \(exercise.name)")

            Button {
                guard Date().timeIntervalSince(lastSlide) > 0.6 else { return }
                editing = EditTarget(id: exercise.id, isRehab: isRehab)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(exercise.name).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("\(exercise.sets) × \(exercise.reps)")
                        Text("·")
                        Text("rest \(exercise.rest) s")
                    }.font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)

            HStack(spacing: 0) {
                RoundIconButton(icon: "minus", size: 30) { adjust(exercise, by: -exercise.increment) }
                Text(weightLabel(exercise))
                    .font(Theme.numerals(14, weight: .bold)).monospacedDigit()
                    .frame(minWidth: 52).lineLimit(1).minimumScaleFactor(0.6)
                RoundIconButton(icon: "plus", size: 30) { adjust(exercise, by: exercise.increment) }
            }
        }
        .dividedRow()
        .sensoryFeedback(.selection, trigger: on) { _, _ in store.haptics }
        .opacity(on ? 1 : 0.75)
        .contextMenu {
            Button { editing = EditTarget(id: exercise.id, isRehab: isRehab) } label: { Label("Edit", systemImage: "pencil") }
            Button(role: .destructive) {
                guard let index else { return }
                store.routines[index].exercises.removeAll { $0.id == exercise.id }
                store.routines[index].rehab.removeAll { $0.id == exercise.id }
            } label: { Label("Delete", systemImage: "trash") }
        }
    }

    private func weightLabel(_ exercise: Exercise) -> String {
        let weight = exercise.weight(at: store.gym)
        if weight == 0 && [.total, .perHand].contains(exercise.kind) { return "Set kg" }
        return exercise.kind.format(weight)
    }

    private func shuffle(_ exercise: Exercise) {
        let wasOn = selected.contains(exercise.id)
        lastSlide = Date()
        editing = nil
        guard let new = store.shuffle(exercise.id, in: routineID) else { return }
        selected.remove(exercise.id)
        if wasOn { selected.insert(new.id) }
    }

    private func libraryMenu(index: Int) -> some View {
        Button { showLibrary = true } label: {
            Label("Add exercise", systemImage: "plus")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading).tapArea()
        }.buttonStyle(PressStyle())
        .sheet(isPresented: $showLibrary, onDismiss: {
            guard addCustom else { return }
            addCustom = false
            let new = Exercise(name: "New exercise", weight: 20)
            store.routines[index].exercises.append(new)
            selected.insert(new.id)
            editing = EditTarget(id: new.id, isRehab: false)
        }) {
            ExerciseSearch(custom: { addCustom = true }) { template in
                if let new = store.addFromLibrary(template, to: routineID) { selected.insert(new.id) }
            }
        }
    }

    private func adjust(_ exercise: Exercise, by delta: Double) {
        store.setWeight(max(0, exercise.weight(at: store.gym) + delta), for: exercise.id, alternative: false)
    }

    private func addButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus").font(.footnote.weight(.medium))
                .foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 12).tapArea()
        }.buttonStyle(.plain)
    }
}

// MARK: - Edit an exercise

struct ExerciseEditSheet: View {
    let routineID: UUID
    let exerciseID: UUID
    let isRehab: Bool
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    private var binding: Binding<Exercise>? {
        guard let r = store.routines.firstIndex(where: { $0.id == routineID }) else { return nil }
        if isRehab {
            guard let i = store.routines[r].rehab.firstIndex(where: { $0.id == exerciseID }) else { return nil }
            return $store.routines[r].rehab[i]
        }
        guard let i = store.routines[r].exercises.firstIndex(where: { $0.id == exerciseID }) else { return nil }
        return $store.routines[r].exercises[i]
    }

    var body: some View {
        NavigationStack {
            Group {
                if let binding {
                    form(binding)
                } else {
                    // The exercise was shuffled or deleted: just close.
                    Color.clear.onAppear { dismiss() }
                }
            }
            .navigationTitle("Exercise").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func form(_ exercise: Binding<Exercise>) -> some View {
        Form {
            Section {
                TextField("Name", text: exercise.name)
                Picker("Weight type", selection: exercise.kind) {
                    ForEach(WeightKind.allCases) { Text($0.title).tag($0) }
                }
                weightField("Weight", value: exercise.weight)
                Toggle("Different weight at Lijnbaan", isOn: Binding(
                    get: { exercise.wrappedValue.lbWeight != nil },
                    set: { exercise.wrappedValue.lbWeight = $0 ? exercise.wrappedValue.weight : nil }))
                if exercise.wrappedValue.lbWeight != nil {
                    weightField("Lijnbaan weight", value: Binding(
                        get: { exercise.wrappedValue.lbWeight ?? 0 },
                        set: { exercise.wrappedValue.lbWeight = $0 }))
                }
                Picker("Step", selection: exercise.increment) {
                    ForEach([0.5, 1, 1.25, 2, 2.5, 5], id: \.self) { Text("\(formatKg($0)) kg").tag($0) }
                }
            } header: { Text("Weight") }

            Section {
                Stepper("Sets: \(exercise.wrappedValue.sets)", value: exercise.sets, in: 1...10)
                Stepper("Reps: \(exercise.wrappedValue.reps)", value: Binding(
                    get: { exercise.wrappedValue.reps },
                    set: { exercise.wrappedValue.reps = $0 }), in: 1...50)
                Stepper("Rest: \(exercise.wrappedValue.rest) s", value: exercise.rest, in: 15...300, step: 15)
                Button("Use suggested rest (\(Exercise.suggestedRest(reps: exercise.wrappedValue.reps)) s)") {
                    exercise.wrappedValue.rest = Exercise.suggestedRest(reps: exercise.wrappedValue.reps)
                }
            } header: { Text("Sets and rest") } footer: {
                Text("The app suggests a heavier weight when your last set reaches \(exercise.wrappedValue.increaseThreshold) reps.")
            }

        }

    }

    private func weightField(_ title: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0", value: value, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
            Text("kg").foregroundStyle(.secondary)
        }
    }
}

/// Slide a row to the right past the threshold to shuffle it.
struct SlideToShuffle<Content: View>: View {
    @EnvironmentObject private var store: WorkoutStore
    var enabled: Bool
    @Binding var lastSlide: Date
    var onShuffle: () -> Void
    @ViewBuilder var content: Content
    @State private var offset: CGFloat = 0
    @State private var armed = false
    private let threshold: CGFloat = 90

    var body: some View {
        ZStack(alignment: .leading) {
            HStack(spacing: 8) {
                Image(systemName: "shuffle").font(.system(size: 18, weight: .bold))
                Text(armed ? "Release to shuffle" : "Shuffle").font(.system(size: 13, weight: .bold))
            }
            .foregroundStyle(armed ? Theme.accent : Color.secondary)
            .padding(.leading, 16)
            .opacity(Double(min(1, offset / threshold)))
            .allowsHitTesting(false)
            content.background(Theme.background).offset(x: offset)
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 18)
                .onChanged { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                    lastSlide = Date()
                    offset = max(0, min(170, value.translation.width))
                    let nowArmed = offset > threshold
                    if nowArmed != armed {
                        armed = nowArmed
                        if nowArmed && store.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
                    }
                }
                .onEnded { _ in
                    if offset > 0 { lastSlide = Date() }
                    if armed {
                        onShuffle()
                        if store.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
                    }
                    armed = false
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) { offset = 0 }
                },
            including: enabled ? .all : .subviews)
        .accessibilityAction(named: "Shuffle") { if enabled { onShuffle() } }
    }
}


/// This week's progress towards your goal and your streak, at the top of the Gym tab.
struct WeekSummary: View {
    @EnvironmentObject private var store: WorkoutStore

    var body: some View {
        let week = Achievements.sessionsThisWeek(store.logs)
        let goal = max(1, store.weeklyGoal)
        let streak = Achievements.weekStreak(store.logs)
        let reached = week >= goal
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week").font(.headline)
                Spacer()
                Text("\(week) / \(goal)").font(.title2.weight(.medium).monospacedDigit())
                    .contentTransition(.numericText())
                    .accessibilityLabel("\(week) of \(goal) sessions")
            }
            HStack(spacing: 6) {
                ForEach(0..<goal, id: \.self) { slot in
                    Capsule().fill(slot < week ? Theme.accent : Theme.border).frame(height: 5)
                }
            }.accessibilityHidden(true)
            if reached || streak > 0 {
                HStack {
                    if reached { Text("Weekly goal reached") }
                    Spacer()
                    if streak > 0 { Text("\(streak) week streak") }
                }.font(.footnote).foregroundStyle(.secondary)
            }
        }.animation(.snappy, value: week)
    }
}

private struct BoulderingSheet: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var date = Date()
    @State private var minutes = 0
    @State private var wins: [Celebration]?

    var body: some View {
        NavigationStack {
            Group {
                if let wins {
                    ScrollView {
                        VStack(spacing: 18) {
                            Image(systemName: "checkmark.circle.fill").font(.largeTitle).foregroundStyle(Theme.lime)
                            Text("Bouldering logged").font(.title2.bold())
                            CelebrationCards(celebrations: wins)
                        }.padding()
                    }
                    .overlay { if !reduceMotion { ConfettiBurst(trigger: 1) } }
                } else {
                    Form {
                        Section {
                            DatePicker("When", selection: $date, in: ...Date())
                            Picker("Duration", selection: $minutes) {
                                Text("Skip").tag(0)
                                ForEach(Array(stride(from: 5, through: 360, by: 5)), id: \.self) { value in
                                    Text("\(value) min").tag(value)
                                }
                            }.pickerStyle(.navigationLink)
                        } footer: {
                            Text("Counts as one session for the week you climbed.")
                        }
                        Button {
                            guard wins == nil else { return }
                            let log = SessionLog.bouldering(at: date, minutes: minutes)
                            wins = Achievements.celebrations(for: log, previous: store.logs, weeklyGoal: store.weeklyGoal)
                            store.add(log)
                        } label: {
                            Label("Save session", systemImage: "figure.climbing")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 44).tapArea()
                        }
                    }
                }
            }
            .navigationTitle("Bouldering").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(wins == nil ? "Cancel" : "Done") { dismiss() }
                }
            }
        }
    }
}
