import Foundation
import SwiftUI

@MainActor
final class WorkoutStore: ObservableObject {
    @Published var draft: Workout { didSet { save(draft, key: "draft.v1") } }
    @Published var presets: [Workout] { didSet { save(presets, key: "presets.v1") } }
    @Published var routines: [Routine] { didSet { save(routines, key: "routines.v1") } }
    @Published var logs: [SessionLog] { didSet { save(logs, key: "logs.v1") } }
    @Published var appearance: AppearanceMode { didSet { defaults.set(appearance.rawValue, forKey: "appearance.v1") } }
    @Published var cue: CueMode { didSet { defaults.set(cue.rawValue, forKey: "cue.v1") } }
    @Published var haptics: Bool { didSet { defaults.set(haptics, forKey: "haptics.v1") } }
    @Published var keepAwake: Bool { didSet { defaults.set(keepAwake, forKey: "awake.v1") } }
    @Published var hiddenExercises: Set<String> {
        didSet { defaults.set(hiddenExercises.sorted(), forKey: "hiddenExercises.v1") }
    }
    /// Get ready countdown before every set in the gym.
    let gymGetReady = 5
    /// Weights you set for exercises that were shuffled out, by lowercase name.
    @Published private(set) var customExercises: [Exercise] = []
    @Published var remembered: [String: Exercise] { didSet { save(remembered, key: "remembered.v1") } }
    /// The current step of the run plan.
    @Published var runStepID: String { didSet { defaults.set(runStepID, forKey: "runStep.v1") } }
    /// Start gym and run sessions with the 10-minute stretch.
    /// Sessions per week you aim for (gym and runs together).
    @Published var weeklyGoal: Int { didSet { defaults.set(weeklyGoal, forKey: "weeklyGoal.v35") } }
    @Published var stretchFirst: Bool { didSet { defaults.set(stretchFirst, forKey: "stretchFirst.v1") } }
    @Published var storageError: String?
    var countdownSeconds: Int {
        get { draft.countdownSeconds }
        set { draft.countdownSeconds = min(10, max(0, newValue)) }
    }
    private let defaults: UserDefaults
    private let folder: URL

    init(defaults: UserDefaults = .standard, storageFolder: URL? = nil) {
        self.defaults = defaults
        let base = storageFolder ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Interval", isDirectory: true)
        folder = base
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        func load<T: Decodable>(_ key: String, fallback: T) -> T {
            guard let data = try? Data(contentsOf: base.appendingPathComponent(key + ".json")),
                  let value = try? JSONDecoder().decode(T.self, from: data) else { return fallback }
            return value
        }
        let loaded: Workout = load("draft.v1", fallback: Workout())
        draft = loaded.validationMessage == nil ? loaded : Workout()
        var savedPresets: [Workout] = load("presets.v1", fallback: Workout.presets)
        // Version 3 moves the run sessions to the Run tab and adds the stretch timer.
        if !defaults.bool(forKey: "presets.v3") {
            savedPresets.removeAll { $0.trackPain }
            if !savedPresets.contains(where: { $0.name == "Stretch · 10 min" }) {
                savedPresets.append(contentsOf: Workout.presets.filter { $0.name == "Stretch · 10 min" })
            }
            defaults.set(true, forKey: "presets.v3")
        }
        presets = savedPresets
        remembered = load("remembered.v1", fallback: [String: Exercise]())
        runStepID = defaults.string(forKey: "runStep.v1") ?? "p1-2"
        stretchFirst = defaults.object(forKey: "stretchFirst.v1") == nil ? true : defaults.bool(forKey: "stretchFirst.v1")
        weeklyGoal = defaults.object(forKey: "weeklyGoal.v35") == nil ? 4 : defaults.integer(forKey: "weeklyGoal.v35")
        var savedRoutines: [Routine] = load("routines.v1", fallback: Routine.starters)
        if !defaults.bool(forKey: "ankleRehab.v31") {
            savedRoutines = Routine.migrateToAnkleRehab(savedRoutines)
            defaults.set(true, forKey: "ankleRehab.v31")
        }
        let upgradeRoutines = !defaults.bool(forKey: "routineDefaults.v32")
        if upgradeRoutines {
            for i in savedRoutines.indices {
                for j in savedRoutines[i].exercises.indices {
                    savedRoutines[i].exercises[j].reps = 8
                }
                for j in savedRoutines[i].rehab.indices {
                    savedRoutines[i].rehab[j].reps = 8
                }
                if !savedRoutines[i].rehab.contains(where: { $0.name == "Single-leg squat" }),
                   let squat = Routine.ankleRehab.last {
                    savedRoutines[i].rehab.append(squat)
                }
                if savedRoutines[i].name == "A · Legs" {
                    savedRoutines[i].exercises.removeAll { $0.name.lowercased() == "leg press" }
                    if let j = savedRoutines[i].exercises.firstIndex(where: { $0.name.lowercased() == "lying hamstring curl" }) {
                        savedRoutines[i].exercises[j].name = "Prone leg curl"
                        savedRoutines[i].exercises[j].weight = 40
                    } else if !savedRoutines[i].exercises.contains(where: { $0.name.lowercased() == "prone leg curl" }) {
                        savedRoutines[i].exercises.append(Exercise(name: "Prone leg curl", weight: 40))
                    }
                }
            }
        }
        let trimPush = !defaults.bool(forKey: "pushSix.v34")
        if trimPush { savedRoutines = Routine.trimPushToSix(savedRoutines) }
        routines = savedRoutines
        logs = load("logs.v1", fallback: [SessionLog]())
        appearance = AppearanceMode(rawValue: defaults.string(forKey: "appearance.v1") ?? "") ?? .dark
        if !defaults.bool(forKey: "beepsDefault.v2") {
            // From 2.1 the cues are beeps only by default.
            defaults.set(CueMode.beeps.rawValue, forKey: "cue.v1")
            defaults.set(true, forKey: "beepsDefault.v2")
        }
        cue = CueMode(rawValue: defaults.string(forKey: "cue.v1") ?? "") ?? .beeps
        haptics = defaults.object(forKey: "haptics.v1") == nil ? true : defaults.bool(forKey: "haptics.v1")
        keepAwake = defaults.object(forKey: "awake.v1") == nil ? true : defaults.bool(forKey: "awake.v1")
        hiddenExercises = Set(defaults.stringArray(forKey: "hiddenExercises.v1") ?? [])
        customExercises = load("customExercises.v1", fallback: [Exercise]())
        if !defaults.bool(forKey: "customExercises.v312") {
            var known = ExerciseLibrary.builtInNames.union(customExercises.map { ExerciseLibrary.key($0.name) })
            known.formUnion(["", "new exercise", "rehab exercise"])
            known.formUnion(Routine.ankleRehab.map { ExerciseLibrary.key($0.name) })
            var imported = customExercises
            for var item in savedRoutines.flatMap({ $0.exercises }) + Array(remembered.values) {
                let key = ExerciseLibrary.key(item.name)
                guard Technogym.station(key) == nil, known.insert(key).inserted else { continue }
                item.id = UUID()
                imported.append(item)
            }
            if save(imported, key: "customExercises.v1") {
                customExercises = imported
                defaults.set(true, forKey: "customExercises.v312")
            }
        }
        if upgradeRoutines || trimPush {
            save(routines, key: "routines.v1")
            if storageError == nil {
                defaults.set(true, forKey: "routineDefaults.v32")
                defaults.set(true, forKey: "pushSix.v34")
            }
        }
    }
    @discardableResult
    private func save<T: Encodable>(_ value: T, key: String) -> Bool {
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: folder.appendingPathComponent(key + ".json"), options: .atomic)
            return true
        } catch {
            storageError = "Your latest changes could not be saved. Please check available storage."
            return false
        }
    }
    func savePreset() {
        var copy = draft
        copy.id = UUID()
        if copy.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { copy.name = "My intervals" }
        presets.append(copy)
    }
}

extension WorkoutStore {
    func updateFavorite() {
        guard draft.validationMessage == nil, let index = presets.firstIndex(where: { $0.id == draft.id }) else { return }
        presets[index] = draft
    }
    func duplicateFavorite(_ workout: Workout) {
        var copy = workout
        copy.id = UUID()
        copy.name += " copy"
        presets.append(copy)
    }
}

// MARK: - Gym

extension WorkoutStore {
    func customNameAvailable(_ name: String) -> Bool {
        let key = ExerciseLibrary.key(name)
        return !key.isEmpty && !ExerciseLibrary.builtInNames.contains(key)
            && !customExercises.contains { ExerciseLibrary.key($0.name) == key }
    }

    /// The library owns its own template. Each routine or session receives a fresh ID.
    func createCustomExercise(_ draft: Exercise) -> Exercise? {
        guard customNameAvailable(draft.name), draft.weight.isFinite, draft.weight >= 0 else { return nil }
        var template = draft
        template.id = UUID()
        template.name = draft.name.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        let updated = [template] + customExercises
        guard save(updated, key: "customExercises.v1") else { return nil }
        customExercises = updated
        hiddenExercises.remove(template.name.lowercased())
        return template
    }

    func freshExercise(_ template: Exercise) -> Exercise {
        if customExercises.contains(where: { $0.id == template.id }) {
            return ExerciseLibrary.fresh(template)
        }
        return ExerciseLibrary.fresh(template, remembered: remembered)
    }

    func syncCustomExercise(_ item: Exercise) {
        let key = ExerciseLibrary.key(item.name)
        guard let i = customExercises.firstIndex(where: { ExerciseLibrary.key($0.name) == key }) else { return }
        var updated = customExercises
        var template = item
        template.id = updated[i].id
        template.name = updated[i].name
        guard template != updated[i] else { return }
        updated[i] = template
        if save(updated, key: "customExercises.v1") { customExercises = updated }
    }

    func exercise(_ id: UUID) -> Exercise? {
        for routine in routines {
            if let match = routine.exercises.first(where: { $0.id == id }) ?? routine.rehab.first(where: { $0.id == id }) {
                return match
            }
        }
        return nil
    }

    /// Writes a change to an exercise in whichever routine holds it.
    func update(_ exercise: Exercise) {
        for r in routines.indices {
            if let i = routines[r].exercises.firstIndex(where: { $0.id == exercise.id }) {
                routines[r].exercises[i] = exercise
                return
            }
            if let i = routines[r].rehab.firstIndex(where: { $0.id == exercise.id }) {
                routines[r].rehab[i] = exercise
                return
            }
        }
    }

    func setWeight(_ weight: Double, for id: UUID, alternative: Bool) {
        guard var item = exercise(id) else { return }
        item.setWeight(weight, at: .regular, alternative: alternative)
        update(item)
        syncCustomExercise(item)
    }

    /// Keeps the weight of an exercise that is not in a routine (picked or swapped in a session).
    func remember(_ exercise: Exercise) {
        syncCustomExercise(exercise)
        remembered[exercise.name.lowercased()] = exercise
    }

    /// Changes a logged exercise into another one, e.g. when you did something else.
    func renameLoggedExercise(logID: UUID, entryID: UUID, to exercise: Exercise) {
        guard let i = logs.firstIndex(where: { $0.id == logID }),
              let j = logs[i].exercises.firstIndex(where: { $0.id == entryID }) else { return }
        logs[i].exercises[j].name = exercise.name
        logs[i].exercises[j].kind = exercise.kind
    }

    func apply(_ suggestion: WeightSuggestion) {
        if exercise(suggestion.exerciseID) == nil {
            var known = customExercises.first { $0.name.lowercased() == suggestion.name.lowercased() }
                ?? remembered[suggestion.name.lowercased()]
                ?? ExerciseLibrary.all.first { $0.name.lowercased() == suggestion.name.lowercased() }
            known?.setWeight(suggestion.to, at: .regular)
            if let known { remember(known) }
            return
        }
        setWeight(suggestion.to, for: suggestion.exerciseID, alternative: suggestion.alternative)
    }

    func add(_ log: SessionLog) {
        let index = logs.firstIndex { $0.date <= log.date } ?? logs.endIndex
        logs.insert(log, at: index)
    }

    /// Saves pain scores. Once the morning score is in, the run plan moves on (green),
    /// stays (orange) or steps back (red) — once per run, and only for the current step.
    @discardableResult
    func updatePain(_ pain: PainCheck, for logID: UUID) -> RunVerdict? {
        guard let index = logs.firstIndex(where: { $0.id == logID }) else { return nil }
        logs[index].pain = pain
        guard let verdict = RunPlan.verdict(for: pain) else { return nil }
        if logs[index].progressed != true, let stepID = logs[index].runStepID, stepID == runStepID,
           let current = RunPlan.index(of: stepID) {
            runStepID = RunPlan.steps[RunPlan.nextIndex(from: current, verdict: verdict)].id
            logs[index].progressed = true
        }
        return verdict
    }

    var runStep: RunStep { RunPlan.index(of: runStepID).map { RunPlan.steps[$0] } ?? RunPlan.steps[0] }

    /// The latest run that still needs its morning score.
    var pendingMorningRun: SessionLog? {
        logs.first { $0.kind == .run && $0.pain != nil && $0.pain?.onWaking == nil }
    }

    /// Slides an exercise out for another from the same muscle group.
    @discardableResult
    func shuffle(_ exerciseID: UUID, in routineID: UUID) -> Exercise? {
        guard let r = routines.firstIndex(where: { $0.id == routineID }),
              let i = routines[r].exercises.firstIndex(where: { $0.id == exerciseID }) else { return nil }
        let old = routines[r].exercises[i]
        let names = Set(routines[r].exercises.map(\.name)).union(hiddenExercises)
        guard let new = ExerciseLibrary.shuffle(old, excluding: names, remembered: remembered) else { return nil }
        remembered[old.name.lowercased()] = old
        routines[r].exercises[i] = new
        return new
    }

    @discardableResult
    func addFromLibrary(_ template: Exercise, to routineID: UUID) -> Exercise? {
        guard let r = routines.firstIndex(where: { $0.id == routineID }) else { return nil }
        let new = freshExercise(template)
        routines[r].exercises.append(new)
        return new
    }

    func restoreStarterRoutines() {
        let names = Set(routines.map(\.name))
        routines.append(contentsOf: Routine.starters.filter { !names.contains($0.name) })
    }
}

