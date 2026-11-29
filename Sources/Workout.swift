import Foundation

enum PhaseKind: String, Codable {
    case warmup, prepare, work, rest, recover, cooldown
    var title: String {
        switch self {
        case .warmup: return "Warm up"
        case .prepare: return "Get ready"
        case .work: return "Work"
        case .rest: return "Rest"
        case .recover: return "Set recovery"
        case .cooldown: return "Cool down"
        }
    }
}

/// An interval timer: Get ready → work → Get ready → rest (beeps at the end of the rest) → work …
/// The Get ready block after work replaces the old end-of-work beeps and has its own length.
struct Workout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "My intervals"
    var warmup = 0
    /// Get ready before the first work interval.
    var getReady = 5
    /// Get ready block after each work interval, before rest, set recovery or cool down.
    var switchTime = 5
    var work = 30
    var rest = 15
    var rounds = 8
    var sets = 1
    var recovery = 60
    var cooldown = 30
    var exercises: [String] = []
    var countdownSeconds = 3
    /// Optional labels, e.g. "Run · 8 km/h" for work and "Walk · 5 km/h" for rest.
    var workName = ""
    var restName = ""
    var warmupName = ""
    var cooldownName = ""
    /// Ask for a 0–10 pain score after the session (run rehab).
    var trackPain = false

    init(id: UUID = UUID(), name: String = "My intervals", warmup: Int = 0, getReady: Int = 5,
         switchTime: Int = 5, work: Int = 30, rest: Int = 15, rounds: Int = 8, sets: Int = 1, recovery: Int = 60,
         cooldown: Int = 30, exercises: [String] = [], countdownSeconds: Int = 3,
         workName: String = "", restName: String = "", warmupName: String = "",
         cooldownName: String = "", trackPain: Bool = false) {
        self.id = id; self.name = name; self.warmup = warmup; self.getReady = getReady; self.switchTime = switchTime
        self.work = work; self.rest = rest; self.rounds = rounds; self.sets = sets
        self.recovery = recovery; self.cooldown = cooldown; self.exercises = exercises
        self.countdownSeconds = countdownSeconds; self.workName = workName; self.restName = restName
        self.warmupName = warmupName; self.cooldownName = cooldownName; self.trackPain = trackPain
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, prepare, warmup, getReady, switchTime, work, rest, rounds, sets, recovery, cooldown,
             exercises, countdownSeconds, workName, restName, warmupName, cooldownName, trackPain
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = Workout()
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? fallback.name
        work = try c.decodeIfPresent(Int.self, forKey: .work) ?? fallback.work
        rest = try c.decodeIfPresent(Int.self, forKey: .rest) ?? fallback.rest
        rounds = try c.decodeIfPresent(Int.self, forKey: .rounds) ?? fallback.rounds
        sets = try c.decodeIfPresent(Int.self, forKey: .sets) ?? fallback.sets
        recovery = try c.decodeIfPresent(Int.self, forKey: .recovery) ?? fallback.recovery
        cooldown = try c.decodeIfPresent(Int.self, forKey: .cooldown) ?? fallback.cooldown
        exercises = try c.decodeIfPresent([String].self, forKey: .exercises) ?? []
        countdownSeconds = try c.decodeIfPresent(Int.self, forKey: .countdownSeconds) ?? fallback.countdownSeconds
        workName = try c.decodeIfPresent(String.self, forKey: .workName) ?? ""
        restName = try c.decodeIfPresent(String.self, forKey: .restName) ?? ""
        warmupName = try c.decodeIfPresent(String.self, forKey: .warmupName) ?? ""
        cooldownName = try c.decodeIfPresent(String.self, forKey: .cooldownName) ?? ""
        trackPain = try c.decodeIfPresent(Bool.self, forKey: .trackPain) ?? false
        if let ready = try c.decodeIfPresent(Int.self, forKey: .getReady) {
            warmup = try c.decodeIfPresent(Int.self, forKey: .warmup) ?? 0
            if let switchTime = try c.decodeIfPresent(Int.self, forKey: .switchTime) {
                getReady = ready
                self.switchTime = switchTime
            } else {
                // Saved by 2.0.0, which used 10 s everywhere: move to the new 5 s blocks.
                getReady = ready == 10 ? 5 : ready
                switchTime = 5
            }
        } else {
            // Timers saved by 1.x had a single "prepare" phase at the start.
            // Short ones become the new Get ready, long ones become a warm up.
            let old = try c.decodeIfPresent(Int.self, forKey: .prepare) ?? 10
            if old > 30 { warmup = old; getReady = 5 } else { warmup = 0; getReady = old == 0 ? 5 : old }
            switchTime = 5
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        try c.encode(warmup, forKey: .warmup); try c.encode(getReady, forKey: .getReady)
        try c.encode(switchTime, forKey: .switchTime)
        try c.encode(work, forKey: .work); try c.encode(rest, forKey: .rest)
        try c.encode(rounds, forKey: .rounds); try c.encode(sets, forKey: .sets)
        try c.encode(recovery, forKey: .recovery); try c.encode(cooldown, forKey: .cooldown)
        try c.encode(exercises, forKey: .exercises); try c.encode(countdownSeconds, forKey: .countdownSeconds)
        try c.encode(workName, forKey: .workName); try c.encode(restName, forKey: .restName)
        try c.encode(warmupName, forKey: .warmupName); try c.encode(cooldownName, forKey: .cooldownName)
        try c.encode(trackPain, forKey: .trackPain)
    }

    var validationMessage: String? {
        guard (1...3600).contains(work) else { return "Work must be between 1 second and 60 minutes." }
        guard [warmup, rest, recovery, cooldown].allSatisfy({ (0...3600).contains($0) }) else {
            return "Each interval must be between 0 and 60 minutes."
        }
        guard (0...30).contains(getReady), (0...30).contains(switchTime) else {
            return "Get ready must be between 0 and 30 seconds."
        }
        guard (1...60).contains(rounds), (1...20).contains(sets) else {
            return "Choose 1–60 rounds and 1–20 sets."
        }
        guard (0...10).contains(countdownSeconds) else { return "Countdown warning must be between 0 and 10 seconds." }
        guard totalDuration <= 10800 else { return "Keep the total workout under 3 hours." }
        return nil
    }
    var totalDuration: Int { phases.reduce(0) { $0 + $1.duration } }
    var workDuration: Int { sets * rounds * work }

    private func label(_ custom: String, _ kind: PhaseKind) -> String {
        let trimmed = custom.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? kind.title : trimmed
    }

    var phases: [WorkoutPhase] {
        var result: [WorkoutPhase] = []
        func append(_ kind: PhaseKind, _ seconds: Int, _ round: Int, _ set: Int, _ name: String) {
            if seconds > 0 {
                result.append(WorkoutPhase(kind: kind, duration: seconds, round: round, set: set, name: name))
            }
        }
        append(.warmup, warmup, 0, 0, label(warmupName, .warmup))
        /// The Get ready block after work, only when something actually follows.
        func switchBlock(_ round: Int, _ set: Int, next: String, nextSeconds: Int) {
            if nextSeconds > 0 { append(.prepare, switchTime, round, set, "Up next: \(next)") }
        }
        for set in 1...max(1, sets) {
            for round in 1...max(1, rounds) {
                let custom = exercises.indices.contains(round - 1)
                    ? exercises[round - 1].trimmingCharacters(in: .whitespacesAndNewlines) : ""
                let name = custom.isEmpty ? label(workName, .work) : custom
                if set == 1 && round == 1 { append(.prepare, getReady, round, set, "Up next: \(name)") }
                append(.work, work, round, set, name)
                if round < rounds {
                    let restLabel = label(restName, .rest)
                    switchBlock(round, set, next: restLabel, nextSeconds: rest)
                    append(.rest, rest, round, set, restLabel)
                }
            }
            if set < sets {
                switchBlock(rounds, set, next: PhaseKind.recover.title, nextSeconds: recovery)
                append(.recover, recovery, rounds, set, PhaseKind.recover.title)
            }
        }
        let cooldownLabel = label(cooldownName, .cooldown)
        switchBlock(rounds, sets, next: cooldownLabel, nextSeconds: cooldown)
        append(.cooldown, cooldown, rounds, sets, cooldownLabel)
        return result
    }

    static var presets: [Workout] {
        [
            Workout(name: "Run session 2", warmup: 300, getReady: 5, work: 60, rest: 120, rounds: 5, sets: 1,
                    recovery: 0, cooldown: 300, workName: "Run · 8 km/h", restName: "Walk · 5 km/h",
                    warmupName: "Walk · 5 km/h", cooldownName: "Walk · 4.5 km/h", trackPain: true),
            Workout(name: "Run session 3", warmup: 300, getReady: 5, work: 90, rest: 120, rounds: 5, sets: 1,
                    recovery: 0, cooldown: 300, workName: "Run · 8 km/h", restName: "Walk · 5 km/h",
                    warmupName: "Walk · 5 km/h", cooldownName: "Walk · 4.5 km/h", trackPain: true),
            Workout(name: "Tabata", getReady: 5, work: 20, rest: 10, rounds: 8, sets: 1, recovery: 60, cooldown: 30),
            Workout(name: "Classic HIIT", getReady: 5, work: 40, rest: 20, rounds: 10, sets: 1, recovery: 60, cooldown: 30),
            Workout(name: "Strength circuit", getReady: 5, work: 45, rest: 20, rounds: 4, sets: 3, recovery: 90, cooldown: 60,
                    exercises: ["Squats", "Push-ups", "Lunges", "Plank"])
        ]
    }
}

struct WorkoutPhase: Equatable {
    let kind: PhaseKind
    let duration: Int
    let round: Int
    let set: Int
    let name: String
}

struct TimelineSnapshot: Equatable {
    let index: Int
    let remaining: Int
    let totalRemaining: Int
    let phaseProgress: Double
    let progress: Double
    let finished: Bool

    static func at(_ elapsed: Double, phases: [WorkoutPhase]) -> TimelineSnapshot {
        let total = phases.reduce(0) { $0 + $1.duration }
        let time = max(0, elapsed)
        var start = 0
        for (index, phase) in phases.enumerated() {
            let end = start + phase.duration
            if time < Double(end) {
                return TimelineSnapshot(index: index, remaining: Int(ceil(Double(end) - time)),
                    totalRemaining: Int(ceil(Double(total) - time)),
                    phaseProgress: min(1, max(0, (time - Double(start)) / Double(phase.duration))),
                    progress: min(1, time / Double(max(1, total))), finished: false)
            }
            start = end
        }
        return TimelineSnapshot(index: max(0, phases.count - 1), remaining: 0, totalRemaining: 0,
                                phaseProgress: 1, progress: 1, finished: true)
    }
}

enum CueMode: String, CaseIterable, Codable {
    case beeps = "Beeps", voice = "Voice", off = "Off"
}

func clockText(_ seconds: Int) -> String {
    let value = max(0, seconds)
    if value >= 3600 {
        return String(format: "%d:%02d:%02d", value / 3600, (value % 3600) / 60, value % 60)
    }
    return String(format: "%02d:%02d", value / 60, value % 60)
}

/// Short human duration: "45 min", "1 h 05 min".
func minutesText(_ seconds: Int) -> String {
    let minutes = Int((Double(max(0, seconds)) / 60).rounded())
    if minutes >= 60 { return String(format: "%d h %02d min", minutes / 60, minutes % 60) }
    return "\(minutes) min"
}

enum CountdownSchedule {
    /// How many seconds of countdown beeps a phase gets.
    /// Get ready blocks beep every second; work that is followed by a Get ready block gets none
    /// (the block takes over); everything else uses the countdown warning.
    static func lead(for phases: [WorkoutPhase], index: Int, warning: Int) -> Int {
        guard phases.indices.contains(index) else { return 0 }
        let phase = phases[index]
        if phase.kind == .prepare { return min(10, phase.duration) }
        let next = phases.indices.contains(index + 1) ? phases[index + 1] : nil
        if phase.kind == .work, next?.kind == .prepare { return 0 }
        return warning
    }

    static func seconds(duration: Int, lead: Int) -> [Int] {
        let count = min(max(0, min(10, lead)), max(0, duration - 1))
        guard count > 0 else { return [] }
        return Array(stride(from: count, through: 1, by: -1))
    }
}
