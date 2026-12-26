import Foundation

enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case legs, glutes, chest, back, shoulders, biceps, triceps, core
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

/// Every exercise the app knows. Weights come from the training database;
/// new exercises start at 0 so you set them the first time.
/// Leg work avoids jumps and impact for the ankle/tendon.
enum ExerciseLibrary {
    static let all: [Exercise] = {
        func e(_ group: MuscleGroup, _ name: String, _ weight: Double, _ kind: WeightKind = .total, reps: Int = 8,
               lb: Double? = nil, alt: String = "", altWeight: Double = 0, altKind: WeightKind = .total,
               increment: Double? = nil) -> Exercise {
            Exercise(name: name, weight: weight, lbWeight: lb, kind: kind, reps: reps, increment: increment,
                     altName: alt, altWeight: altWeight, altKind: altKind, group: group)
        }
        return [
            // Legs
            e(.legs, "Leg press", 100),
            e(.legs, "Leg extension", 65, lb: 55),
            e(.legs, "Prone leg curl", 40),
            e(.legs, "Seated leg curl", 0),
            e(.legs, "Hack squat machine", 0, reps: 8),
            e(.legs, "Smith machine squat", 0, reps: 8),
            e(.legs, "Goblet squat", 0),
            e(.legs, "Romanian deadlift (dumbbells)", 0, .perHand),
            // Glutes and hips
            e(.glutes, "Hip abduction", 70, reps: 8),
            e(.glutes, "Hip adduction", 40, reps: 8, lb: 25),
            e(.glutes, "Glute bridge", 10, .added),
            e(.glutes, "Hip thrust machine", 0),
            e(.glutes, "Cable kickback", 0, reps: 8, increment: 1.25),
            e(.glutes, "Cable pull-through", 0, reps: 8),
            // Chest
            e(.chest, "Barbell bench press", 35, reps: 8, alt: "Chest press machine", altWeight: 50),
            e(.chest, "Incline barbell bench press", 30, reps: 8),
            e(.chest, "Incline bench press", 20, reps: 8),
            e(.chest, "Incline dumbbell press", 14, .perHand),
            e(.chest, "Chest press machine", 50),
            e(.chest, "Pec fly machine", 25, reps: 8),
            e(.chest, "Cable fly", 0, reps: 8, increment: 1.25),
            e(.chest, "Push-up", 0, .bodyweight, reps: 8),
            // Shoulders
            e(.shoulders, "Seated dumbbell press", 10, .perHand, alt: "Neutral-grip seated press", altWeight: 8),
            e(.shoulders, "Neutral-grip seated press", 8),
            e(.shoulders, "Lateral raise", 6, .perHand, reps: 8),
            e(.shoulders, "Delts machine", 35, reps: 8),
            e(.shoulders, "Seated rear delt fly", 4, .perHand, reps: 8),
            e(.shoulders, "Cable lateral raise", 0, reps: 8, increment: 1.25),
            e(.shoulders, "Face pull", 0, reps: 8),
            e(.shoulders, "Machine shoulder press", 0),
            e(.shoulders, "Arnold press", 0, .perHand),
            // Back
            e(.back, "Lat pulldown", 60, alt: "Assisted pull-up", altWeight: 35, altKind: .assist),
            e(.back, "Assisted pull-up", 35, .assist, reps: 8),
            e(.back, "Low row machine", 65, alt: "Seated cable row", altWeight: 40),
            e(.back, "Seated cable row", 40),
            e(.back, "Incline dumbbell row", 18, .perHand),
            e(.back, "Upper back machine", 45, reps: 8, alt: "Dumbbell shrug", altWeight: 14, altKind: .perHand),
            e(.back, "Dumbbell shrug", 14, .perHand, reps: 8),
            e(.back, "Straight-arm pulldown", 0, reps: 8),
            e(.back, "Single-arm cable row", 0),
            e(.back, "Chest-supported T-bar row", 0),
            // Biceps
            e(.biceps, "Hammer curl", 8, .perHand, alt: "Concentration curl", altWeight: 8, altKind: .perHand),
            e(.biceps, "Cable face-away curl", 20),
            e(.biceps, "Concentration curl", 8, .perHand),
            e(.biceps, "Preacher curl machine", 0),
            e(.biceps, "Incline dumbbell curl", 0, .perHand),
            e(.biceps, "Cable curl", 0, reps: 8),
            // Triceps
            e(.triceps, "Rope pushdown", 22.5, reps: 8, alt: "Arm extension machine", altWeight: 50),
            e(.triceps, "Overhead triceps extension", 12),
            e(.triceps, "Arm extension machine", 50),
            e(.triceps, "Single-arm cable pushdown", 0, reps: 8, increment: 1.25),
            e(.triceps, "Assisted dip machine", 0, .assist),
            e(.triceps, "EZ-bar skull crusher", 0),
            // Core
            e(.core, "Abdominal crunch machine", 35, reps: 8),
            e(.core, "Russian twist", 6, reps: 8, increment: 2),
            e(.core, "Reverse crunch", 0, .bodyweight, reps: 8),
            e(.core, "Cable crunch", 0, reps: 8),
            e(.core, "Dead bug", 0, .bodyweight),
            e(.core, "Pallof press", 0, reps: 8, increment: 1.25)
        ] + Technogym.exercises
    }()

    private static let groups: [String: MuscleGroup] = {
        var map: [String: MuscleGroup] = [:]
        for exercise in all { if let group = exercise.group { map[exercise.name.lowercased()] = group } }
        // Old names used in 2.x routines.
        map["abdominal crunch"] = .core
        return map
    }()

    static func group(of name: String) -> MuscleGroup? { groups[name.lowercased()] }

    /// Not possible yet because of the ankle/tendon: never picked by shuffle.
    static let notYet: Set<String> = {
        let blocked: Set<String> = ["leg press", "hack squat machine", "smith machine squat", "goblet squat"]
        return blocked.union(Technogym.stations.filter { blocked.contains($0.movement.lowercased()) }.map { $0.name.lowercased() })
    }()

    static func exercises(in group: MuscleGroup) -> [Exercise] { all.filter { $0.group == group } }

    /// A different exercise from the same muscle group, not already in the routine.
    /// `remembered` gives back weights you set before for an exercise with that name.
    static func shuffle(_ exercise: Exercise, excluding names: Set<String>,
                        remembered: [String: Exercise] = [:],
                        pick: (Int) -> Int = { Int.random(in: 0..<$0) }) -> Exercise? {
        guard let group = exercise.group else { return nil }
        let taken = Set(names.map { $0.lowercased() }).union([exercise.name.lowercased()])
        let branded = Technogym.station(exercise.name) != nil
        let movements = Set(taken.map { Technogym.station($0)?.movement.lowercased() ?? $0 })
        let options = exercises(in: group).filter {
            let item = Technogym.station($0.name)
            guard branded == (item != nil), !movements.contains(item?.movement.lowercased() ?? $0.name.lowercased()) else { return false }
            return !taken.contains($0.name.lowercased()) && !notYet.contains($0.name.lowercased())
        }
        guard !options.isEmpty else { return nil }
        let template = options[max(0, min(options.count - 1, pick(options.count)))]
        return fresh(template, remembered: remembered)
    }

    /// A copy with its own id, using your remembered weights if you had them.
    static func fresh(_ template: Exercise, remembered: [String: Exercise] = [:]) -> Exercise {
        var copy = remembered[template.name.lowercased()] ?? template
        copy.id = UUID()
        if copy.group == nil { copy.group = template.group }
        return copy
    }
}


extension ExerciseLibrary {
    static func matches(_ name: String, query: String, group: MuscleGroup? = nil) -> Bool {
        let text = name + " " + Technogym.keywords(name)
        return query.split { !$0.isLetter && !$0.isNumber }.allSatisfy {
            text.localizedStandardContains(String($0)) || group?.title.lowercased() == $0.lowercased()
        }
    }

    static func search(_ query: String, excluding: Set<String>) -> [Exercise] {
        all.filter {
            let key = $0.name.lowercased()
            return !notYet.contains(key) && !excluding.contains(key)
                && matches($0.name, query: query, group: $0.group)
        }
    }
}
