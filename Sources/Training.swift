import Foundation

/// How a weight should be read: total load, per dumbbell, machine assistance, added load or body weight.
enum WeightKind: String, Codable, CaseIterable, Identifiable {
    case total, perHand, assist, added, bodyweight
    var id: String { rawValue }
    var title: String {
        switch self {
        case .total: return "Total"
        case .perHand: return "Per hand"
        case .assist: return "Assistance"
        case .added: return "Added"
        case .bodyweight: return "Body weight"
        }
    }
    func format(_ kg: Double) -> String {
        let value = formatKg(kg)
        switch self {
        case .total: return "\(value) kg"
        case .perHand: return "\(value) kg p/h"
        case .assist: return "\(value) kg assist"
        case .added: return "+\(value) kg"
        case .bodyweight: return kg > 0 ? "BW +\(value) kg" : "Body weight"
        }
    }
}

func formatKg(_ kg: Double) -> String {
    let rounded = (kg * 100).rounded() / 100
    if rounded == rounded.rounded() { return String(Int(rounded)) }
    var text = String(format: "%.2f", rounded)
    while text.hasSuffix("0") { text.removeLast() }
    return text
}

enum GymLocation: String, Codable, CaseIterable, Identifiable {
    case regular = "Regular", lijnbaan = "Lijnbaan"
    var id: String { rawValue }
}

struct Exercise: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var weight: Double
    /// A different weight on the Lijnbaan machines, if they differ.
    var lbWeight: Double?
    var kind: WeightKind = .total
    var sets = 3
    var reps = 8
    /// Rest between sets in seconds.
    var rest: Int
    var increment = 2.5
    /// Use this one when the machine is taken.
    var altName = ""
    var altWeight: Double = 0
    var altKind: WeightKind = .total
    /// Used to shuffle within the same muscle group.
    var group: MuscleGroup?

    init(id: UUID = UUID(), name: String, weight: Double, lbWeight: Double? = nil, kind: WeightKind = .total,
         sets: Int = 3, reps: Int = 8, rest: Int? = nil, increment: Double? = nil,
         altName: String = "", altWeight: Double = 0, altKind: WeightKind = .total, group: MuscleGroup? = nil) {
        self.id = id; self.name = name; self.weight = weight; self.lbWeight = lbWeight; self.kind = kind
        self.sets = sets; self.reps = reps
        self.rest = rest ?? Exercise.suggestedRest(reps: reps)
        self.increment = increment ?? (kind == .perHand ? 1 : 2.5)
        self.altName = altName; self.altWeight = altWeight; self.altKind = altKind
        self.group = group ?? ExerciseLibrary.group(of: name)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, weight, lbWeight, kind, sets, reps, rest, increment, altName, altWeight, altKind, group
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Exercise"
        weight = try c.decodeIfPresent(Double.self, forKey: .weight) ?? 0
        lbWeight = try c.decodeIfPresent(Double.self, forKey: .lbWeight)
        kind = try c.decodeIfPresent(WeightKind.self, forKey: .kind) ?? .total
        sets = try c.decodeIfPresent(Int.self, forKey: .sets) ?? 3
        reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 8
        rest = try c.decodeIfPresent(Int.self, forKey: .rest) ?? Exercise.suggestedRest(reps: reps)
        increment = try c.decodeIfPresent(Double.self, forKey: .increment) ?? 2.5
        altName = try c.decodeIfPresent(String.self, forKey: .altName) ?? ""
        altWeight = try c.decodeIfPresent(Double.self, forKey: .altWeight) ?? 0
        altKind = try c.decodeIfPresent(WeightKind.self, forKey: .altKind) ?? .total
        group = try c.decodeIfPresent(MuscleGroup.self, forKey: .group) ?? ExerciseLibrary.group(of: name)
    }

    var hasAlternative: Bool { !altName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Heavier, low-rep sets get more rest. 60–90 seconds, as in the training plan.
    static func suggestedRest(reps: Int) -> Int {
        if reps <= 8 { return 90 }
        if reps <= 10 { return 75 }
        return 60
    }

    func weight(at gym: GymLocation, alternative: Bool = false) -> Double {
        if alternative { return altWeight }
        if gym == .lijnbaan, let lbWeight { return lbWeight }
        return weight
    }
    mutating func setWeight(_ value: Double, at gym: GymLocation, alternative: Bool = false) {
        let clean = max(0, (value * 100).rounded() / 100)
        if alternative { altWeight = clean; return }
        if gym == .lijnbaan, lbWeight != nil { lbWeight = clean } else { weight = clean }
    }
    func displayName(alternative: Bool) -> String { alternative && hasAlternative ? altName : name }
    func displayKind(alternative: Bool) -> WeightKind { alternative && hasAlternative ? altKind : kind }

    /// The plan's rule: 12+ clean reps on the last set means it is time to go up.
    var increaseThreshold: Int { max(12, reps + 2) }
}

struct Routine: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var subtitle: String
    var exercises: [Exercise]
    /// Rehab work is listed separately and can be added to the end of a session.
    var rehab: [Exercise] = []
    /// Rest between two different exercises, in seconds.
    var transition = 120
    var symbol = "dumbbell"

    init(id: UUID = UUID(), name: String, subtitle: String, exercises: [Exercise], rehab: [Exercise] = [],
         transition: Int = 120, symbol: String = "dumbbell") {
        self.id = id; self.name = name; self.subtitle = subtitle; self.exercises = exercises
        self.rehab = rehab; self.transition = transition; self.symbol = symbol
    }

    func duplicate(existing: [Routine]) -> Routine {
        let used = Set(existing.map { $0.name.lowercased() })
        let base = name + " · Copy"
        var title = base
        var number = 2
        while used.contains(title.lowercased()) {
            title = base + " " + String(number)
            number += 1
        }
        func fresh(_ source: Exercise) -> Exercise {
            var copy = source
            copy.id = UUID()
            return copy
        }
        return Routine(name: title, subtitle: subtitle, exercises: exercises.map(fresh),
                       rehab: rehab.map(fresh), transition: transition, symbol: symbol)
    }

    private enum CodingKeys: String, CodingKey { case id, name, subtitle, exercises, rehab, transition, symbol }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Routine"
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        exercises = try c.decodeIfPresent([Exercise].self, forKey: .exercises) ?? []
        rehab = try c.decodeIfPresent([Exercise].self, forKey: .rehab) ?? []
        transition = try c.decodeIfPresent(Int.self, forKey: .transition) ?? 120
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol) ?? "dumbbell"
    }
}

/// One exercise as it will be done in a session.
struct PlannedExercise: Equatable, Identifiable {
    var id: UUID { exercise.id }
    var exercise: Exercise
    var isRehab = false
    var alternative = false
}

enum GymPlan {
    /// Rough time per set (reps at ~3 s plus setting up).
    static func setSeconds(reps: Int) -> Int { reps * 3 + 15 }

    /// Estimated length of a session, including rest and get ready between sets of the same exercise.
    static func estimate(_ items: [PlannedExercise], getReady: Int) -> Int {
        guard !items.isEmpty else { return 0 }
        var total = 0
        for item in items {
            let sets = max(1, item.exercise.sets)
            total += sets * setSeconds(reps: item.exercise.reps)
            total += (sets - 1) * (item.exercise.rest + getReady)
        }
        return total
    }
}

// MARK: - Log

struct SetLog: Codable, Equatable {
    var reps: Int
    var weight: Double
}

struct ExerciseLog: Codable, Equatable, Identifiable {
    var id = UUID()
    var exerciseID: UUID
    var name: String
    var kind: WeightKind
    var isRehab = false
    var sets: [SetLog]
    var topWeight: Double { sets.map(\.weight).max() ?? 0 }
}

/// Pain scores on the 0–10 scale. Morning scores can be added later.
struct PainCheck: Codable, Equatable {
    var lastInterval: Int?
    var rightAfter: Int?
    var onWaking: Int?
    var hourLater: Int?
    var isComplete: Bool { lastInterval != nil && rightAfter != nil && onWaking != nil && hourLater != nil }
    var worst: Int? { [lastInterval, rightAfter, onWaking, hourLater].compactMap { $0 }.max() }
}

enum LogKind: String, Codable { case gym, run, timer, bouldering }

struct SessionLog: Codable, Identifiable, Equatable {
    var id = UUID()
    var date: Date
    var kind: LogKind
    var title: String
    var gym: GymLocation?
    var duration: Int
    var exercises: [ExerciseLog] = []
    var pain: PainCheck?
    /// Which step of the run plan this was, and whether its result already moved the plan.
    var runStepID: String?
    var progressed: Bool?

    static func bouldering(at date: Date, minutes: Int = 0) -> SessionLog {
        SessionLog(date: date, kind: .bouldering, title: "Bouldering", duration: minutes * 60)
    }

    var volume: Double {
        exercises.filter { !$0.isRehab && $0.kind != .assist }
            .reduce(0) { sum, entry in
                sum + entry.sets.reduce(0) { $0 + Double($1.reps) * $1.weight * (entry.kind == .perHand ? 2 : 1) }
            }
    }
}

struct WeightSuggestion: Equatable, Identifiable {
    var id: UUID { exerciseID }
    let exerciseID: UUID
    let name: String
    let alternative: Bool
    let kind: WeightKind
    let from: Double
    let to: Double
    let reps: Int
}

enum Progression {
    /// Suggest an increase for each exercise whose last set reached the threshold.
    static func suggestions(for items: [PlannedExercise], logs: [ExerciseLog]) -> [WeightSuggestion] {
        items.compactMap { item in
            guard !item.isRehab, item.exercise.displayKind(alternative: item.alternative) != .assist,
                  let log = logs.first(where: { $0.exerciseID == item.exercise.id }),
                  let last = log.sets.last, last.reps >= item.exercise.increaseThreshold else { return nil }
            return WeightSuggestion(exerciseID: item.exercise.id, name: log.name, alternative: item.alternative,
                                    kind: log.kind, from: last.weight, to: last.weight + item.exercise.increment,
                                    reps: last.reps)
        }
    }

    /// Top weight per session for one exercise name, oldest first.
    static func history(of name: String, in logs: [SessionLog]) -> [(date: Date, weight: Double, reps: Int)] {
        logs.sorted { $0.date < $1.date }.compactMap { session in
            guard let entry = session.exercises.first(where: { $0.name == name }), !entry.sets.isEmpty else { return nil }
            let best = entry.sets.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) }!
            return (session.date, best.weight, best.reps)
        }
    }
}

// MARK: - Starter routines (from the training plan)

extension Routine {
    /// Your standing rehab: ankle inversions and single-leg calf raises.
    static var ankleRehab: [Exercise] {
        [
            Exercise(name: "Ankle inversion (cable)", weight: 7.5, sets: 3, reps: 8, rest: 45, increment: 1),
            Exercise(name: "Single-leg calf raise", weight: 0, kind: .bodyweight, sets: 2, reps: 8, rest: 45),
            Exercise(name: "Single-leg squat", weight: 0, kind: .bodyweight, sets: 2, reps: 8, rest: 45)
        ]
    }
    static let oldRehabNames: Set<String> = ["cable inversion", "ankle inversion (cable)", "single-leg calf raise", "single-leg squat"]

    static var starters: [Routine] {
        [
            Routine(name: "A · Legs", subtitle: "Legs and glutes", exercises: [
                Exercise(name: "Leg extension", weight: 65, lbWeight: 55, reps: 8),
                Exercise(name: "Prone leg curl", weight: 40, reps: 8),
                Exercise(name: "Hip abduction", weight: 70, reps: 8),
                Exercise(name: "Hip adduction", weight: 40, lbWeight: 25, reps: 8),
                Exercise(name: "Glute bridge", weight: 10, kind: .added, reps: 8)
            ], rehab: ankleRehab, symbol: "figure.strengthtraining.functional"),
            Routine(name: "B · Push", subtitle: "Chest, shoulders, triceps", exercises: [
                Exercise(name: "Barbell bench press", weight: 35, reps: 8,
                         altName: "Chest press machine", altWeight: 50),
                Exercise(name: "Incline dumbbell press", weight: 14, kind: .perHand, reps: 8),
                Exercise(name: "Seated dumbbell press", weight: 10, kind: .perHand, reps: 8,
                         altName: "Neutral-grip seated press", altWeight: 8),
                Exercise(name: "Lateral raise", weight: 6, kind: .perHand, reps: 8),
                Exercise(name: "Pec fly machine", weight: 25, reps: 8),
                Exercise(name: "Rope pushdown", weight: 22.5, reps: 8,
                         altName: "Arm extension machine", altWeight: 50)
            ], rehab: ankleRehab, symbol: "figure.strengthtraining.traditional"),
            Routine(name: "C · Pull", subtitle: "Back and biceps", exercises: [
                Exercise(name: "Lat pulldown", weight: 60, reps: 8,
                         altName: "Assisted pull-up", altWeight: 35, altKind: .assist),
                Exercise(name: "Low row machine", weight: 65, reps: 8,
                         altName: "Seated cable row", altWeight: 40),
                Exercise(name: "Incline dumbbell row", weight: 18, kind: .perHand, reps: 8),
                Exercise(name: "Seated rear delt fly", weight: 4, kind: .perHand, reps: 8),
                Exercise(name: "Hammer curl", weight: 8, kind: .perHand, reps: 8,
                         altName: "Concentration curl", altWeight: 8, altKind: .perHand),
                Exercise(name: "Cable face-away curl", weight: 20, reps: 8)
            ], rehab: ankleRehab, symbol: "figure.rower"),
            Routine(name: "Back day", subtitle: "Full back, no biceps", exercises: [
                Exercise(name: "Lat pulldown", weight: 60, reps: 8),
                Exercise(name: "Assisted pull-up", weight: 35, kind: .assist, reps: 8),
                Exercise(name: "Low row machine", weight: 65, reps: 8,
                         altName: "Seated cable row", altWeight: 40),
                Exercise(name: "Incline dumbbell row", weight: 18, kind: .perHand, reps: 8),
                Exercise(name: "Upper back machine", weight: 45, reps: 8,
                         altName: "Dumbbell shrug", altWeight: 14, altKind: .perHand),
                Exercise(name: "Seated rear delt fly", weight: 4, kind: .perHand, reps: 8)
            ], rehab: ankleRehab, symbol: "figure.climbing")
        ]
    }

    /// B · Push stays at 6 exercises: takes out Incline bench press and Delts machine
    /// if 3.3 added them on top. Both stay in the library, so shuffle can still pick them.
    static func trimPushToSix(_ routines: [Routine]) -> [Routine] {
        routines.map { routine in
            guard routine.name == "B · Push", routine.exercises.count > 6 else { return routine }
            var r = routine
            for name in ["incline bench press", "delts machine"] where r.exercises.count > 6 {
                r.exercises.removeAll { $0.name.lowercased() == name }
            }
            return r
        }
    }

    /// Brings saved routines in line: ankle rehab everywhere (keeping your weights),
    /// no shoulder rehab, no leg press in A for now.
    static func migrateToAnkleRehab(_ routines: [Routine]) -> [Routine] {
        routines.map { routine in
            var r = routine
            let kept = r.rehab.filter { oldRehabNames.contains($0.name.lowercased()) }
            r.rehab = ankleRehab.map { fresh in
                let lower = fresh.name.lowercased()
                if var match = kept.first(where: {
                    $0.name.lowercased() == lower || (lower.hasPrefix("ankle inversion") && $0.name.lowercased() == "cable inversion")
                }) {
                    match.name = fresh.name
                    return match
                }
                return fresh
            }
            if r.name == "A · Legs" {
                r.exercises.removeAll { $0.name.lowercased() == "leg press" }
                if let i = r.exercises.firstIndex(where: { $0.name.lowercased() == "leg extension" }), i > 0 {
                    r.exercises.insert(r.exercises.remove(at: i), at: 0)
                }
                r.subtitle = "Legs and glutes"
            }
            return r
        }
    }
}

