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
    @Published var gym: GymLocation { didSet { defaults.set(gym.rawValue, forKey: "gym.v1") } }
    /// Get ready countdown before every set in the gym.
    @Published var gymGetReady: Int { didSet { defaults.set(gymGetReady, forKey: "gymGetReady.v1") } }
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
        // Version 2 adds the run sessions to existing favorites once.
        if !defaults.bool(forKey: "runPresets.v2") {
            let names = Set(savedPresets.map(\.name))
            let runs = Workout.presets.filter { $0.trackPain && !names.contains($0.name) }
            savedPresets.insert(contentsOf: runs, at: 0)
            defaults.set(true, forKey: "runPresets.v2")
        }
        presets = savedPresets
        routines = load("routines.v1", fallback: Routine.starters)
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
        gym = GymLocation(rawValue: defaults.string(forKey: "gym.v1") ?? "") ?? .regular
        gymGetReady = defaults.object(forKey: "gymGetReady.v1") == nil ? 10 : defaults.integer(forKey: "gymGetReady.v1")
    }
    private func save<T: Encodable>(_ value: T, key: String) {
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: folder.appendingPathComponent(key + ".json"), options: .atomic)
        } catch { storageError = "Your latest changes could not be saved. Please check available storage." }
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
        item.setWeight(weight, at: gym, alternative: alternative)
        update(item)
    }

    func apply(_ suggestion: WeightSuggestion) {
        setWeight(suggestion.to, for: suggestion.exerciseID, alternative: suggestion.alternative)
    }

    func add(_ log: SessionLog) { logs.insert(log, at: 0) }

    func updatePain(_ pain: PainCheck, for logID: UUID) {
        guard let index = logs.firstIndex(where: { $0.id == logID }) else { return }
        logs[index].pain = pain
    }

    func restoreStarterRoutines() {
        let names = Set(routines.map(\.name))
        routines.append(contentsOf: Routine.starters.filter { !names.contains($0.name) })
    }
}
