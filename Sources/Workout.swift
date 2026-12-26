import Foundation

enum PhaseKind: String, Codable {
    case warmup, prepare, work, rest, recover, cooldown, stretch
    var title: String {
        switch self {
        case .warmup: return "Warm up"
        case .prepare: return "Get ready"
        case .work: return "Work"
        case .rest: return "Rest"
        case .recover: return "Recovery"
        case .cooldown: return "Cool down"
        case .stretch: return "Stretch"
        }
    }
}

/// One card in the timer builder.
enum BlockKind: String, Codable, CaseIterable, Identifiable {
    case getReady, work, rest, warmup, cooldown, stretch, exercise
    var id: String { rawValue }
    var title: String {
        switch self {
        case .getReady: return "Get ready"
        case .exercise: return "Exercise (untimed)"
        case .work: return "Work"
        case .rest: return "Rest"
        case .warmup: return "Warm up"
        case .cooldown: return "Cool down"
        case .stretch: return "Stretch"
        }
    }
    var phase: PhaseKind {
        switch self {
        case .getReady: return .prepare
        case .work, .exercise: return .work
        case .rest: return .rest
        case .warmup: return .warmup
        case .cooldown: return .cooldown
        case .stretch: return .stretch
        }
    }
    var defaultSeconds: Int {
        switch self {
        case .getReady: return 5
        case .exercise: return 1
        case .work: return 30
        case .rest: return 15
        case .warmup, .cooldown: return 300
        case .stretch: return 60
        }
    }
}

struct TimerBlock: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: BlockKind
    /// Length of the block. For a stretch block: the length of each stretch.
    var seconds: Int
    /// Optional label, e.g. "Squats" or "Run · 8 km/h".
    var name = ""
    /// Stretch only: how many stretches, and the switch time between them.
    var count = 10
    var gap = 5

    init(id: UUID = UUID(), _ kind: BlockKind, _ seconds: Int? = nil, name: String = "", count: Int = 10, gap: Int = 5) {
        self.id = id; self.kind = kind; self.seconds = seconds ?? kind.defaultSeconds
        self.name = name; self.count = count; self.gap = gap
    }

    var label: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? kind.title : trimmed
    }
    /// Total length of this block once expanded.
    var duration: Int {
        if kind == .exercise { return 0 }
        if kind == .getReady { return 5 }
        return kind == .stretch ? max(1, count) * seconds + max(0, count - 1) * gap : seconds
    }

    static var stretch: TimerBlock { TimerBlock(.stretch, 60, count: 10, gap: 5) }
}

/// Ten one-minute stretches, gentle on the ankle (no standing calf stretches).
enum Stretches {
    static let names = [
        "Hip flexors · left", "Hip flexors · right",
        "Hamstrings · left", "Hamstrings · right",
        "Glutes, figure 4 · left", "Glutes, figure 4 · right",
        "Quads, lying on your side",
        "Chest & front shoulders",
        "Lats & side body",
        "Upper back & neck"
    ]
    static func name(_ index: Int) -> String { names[index % names.count] }
}

/// A timer built from blocks: Before (once) → Loop × rounds → After (once).
/// On the final round, rest or get-ready blocks at the end of the loop are skipped.
struct Workout: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "My intervals"
    var before: [TimerBlock] = []
    var loop: [TimerBlock] = [TimerBlock(.getReady, 5), TimerBlock(.work, 30), TimerBlock(.rest, 15)]
    var after: [TimerBlock] = []
    var rounds = 8
    var countdownSeconds = 3
    /// Ask for a 0–10 pain score afterwards (run rehab).
    var trackPain = false

    init(id: UUID = UUID(), name: String = "My intervals", before: [TimerBlock] = [],
         loop: [TimerBlock] = [TimerBlock(.getReady, 5), TimerBlock(.work, 30), TimerBlock(.rest, 15)],
         after: [TimerBlock] = [], rounds: Int = 8, countdownSeconds: Int = 3, trackPain: Bool = false) {
        self.id = id; self.name = name; self.before = before; self.loop = loop; self.after = after
        self.rounds = rounds; self.countdownSeconds = countdownSeconds; self.trackPain = trackPain
    }

    /// The classic shape: get ready, work, rest, looped.
    static func simple(name: String = "My intervals", getReady: Int = 5, work: Int, rest: Int, rounds: Int,
                       warmup: Int = 0, cooldown: Int = 0) -> Workout {
        Workout(name: name,
                before: warmup > 0 ? [TimerBlock(.warmup, warmup)] : [],
                loop: [TimerBlock(.getReady, getReady), TimerBlock(.work, work), TimerBlock(.rest, rest)]
                    .filter { $0.seconds > 0 || $0.kind == .work },
                after: cooldown > 0 ? [TimerBlock(.cooldown, cooldown)] : [],
                rounds: rounds)
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, before, loop, after, rounds, countdownSeconds, trackPain
        // Version 1 and 2 fields, read once for migration.
        case prepare, warmup, getReady, switchTime, work, rest, sets, recovery, cooldown, exercises,
             workName, restName, warmupName, cooldownName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "My intervals"
        countdownSeconds = try c.decodeIfPresent(Int.self, forKey: .countdownSeconds) ?? 3
        trackPain = try c.decodeIfPresent(Bool.self, forKey: .trackPain) ?? false
        if let loop = try c.decodeIfPresent([TimerBlock].self, forKey: .loop) {
            self.loop = loop
            before = try c.decodeIfPresent([TimerBlock].self, forKey: .before) ?? []
            after = try c.decodeIfPresent([TimerBlock].self, forKey: .after) ?? []
            rounds = try c.decodeIfPresent(Int.self, forKey: .rounds) ?? 8
            return
        }
        // Migrate an older fixed-shape timer into blocks.
        let work = try c.decodeIfPresent(Int.self, forKey: .work) ?? 30
        let rest = try c.decodeIfPresent(Int.self, forKey: .rest) ?? 15
        let oldRounds = max(1, try c.decodeIfPresent(Int.self, forKey: .rounds) ?? 8)
        let sets = max(1, try c.decodeIfPresent(Int.self, forKey: .sets) ?? 1)
        let recovery = try c.decodeIfPresent(Int.self, forKey: .recovery) ?? 0
        let cooldown = try c.decodeIfPresent(Int.self, forKey: .cooldown) ?? 0
        let exercises = (try c.decodeIfPresent([String].self, forKey: .exercises) ?? [])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let workName = try c.decodeIfPresent(String.self, forKey: .workName) ?? ""
        let restName = try c.decodeIfPresent(String.self, forKey: .restName) ?? ""
        let warmupName = try c.decodeIfPresent(String.self, forKey: .warmupName) ?? ""
        let cooldownName = try c.decodeIfPresent(String.self, forKey: .cooldownName) ?? ""
        var warmup = try c.decodeIfPresent(Int.self, forKey: .warmup) ?? 0
        var ready = try c.decodeIfPresent(Int.self, forKey: .getReady) ?? 5
        if let old = try c.decodeIfPresent(Int.self, forKey: .prepare) {
            if old > 30 { warmup = old } else if old > 0 { ready = old }
        }
        if ready == 10 { ready = 5 }

        if exercises.contains(where: { !$0.isEmpty }) {
            // A circuit: each exercise once per loop, the loop repeats per set.
            let names = Array(exercises.prefix(oldRounds))
            loop = []
            for (index, exercise) in names.enumerated() {
                loop.append(TimerBlock(.getReady, ready))
                loop.append(TimerBlock(.work, work, name: exercise.isEmpty ? workName : exercise))
                if rest > 0 && index < names.count - 1 { loop.append(TimerBlock(.rest, rest, name: restName)) }
            }
            if recovery > 0 && sets > 1 { loop.append(TimerBlock(.rest, recovery, name: "Recovery")) }
            rounds = sets
        } else {
            loop = [TimerBlock(.getReady, ready), TimerBlock(.work, work, name: workName)]
            if rest > 0 { loop.append(TimerBlock(.rest, rest, name: restName)) }
            rounds = oldRounds * sets
        }
        loop = loop.filter { $0.seconds > 0 }
        before = warmup > 0 ? [TimerBlock(.warmup, warmup, name: warmupName)] : []
        after = cooldown > 0 ? [TimerBlock(.cooldown, cooldown, name: cooldownName)] : []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
        try c.encode(before, forKey: .before); try c.encode(loop, forKey: .loop); try c.encode(after, forKey: .after)
        try c.encode(rounds, forKey: .rounds); try c.encode(countdownSeconds, forKey: .countdownSeconds)
        try c.encode(trackPain, forKey: .trackPain)
    }

    var validationMessage: String? {
        guard loop.contains(where: { ($0.kind != .getReady && $0.seconds > 0) || $0.kind == .exercise }) else {
            return "Add at least one Work, Rest or Exercise block to the loop."
        }
        let all = before + loop + after
        guard all.allSatisfy({ (0...3600).contains($0.seconds) }) else { return "Each block must be under 60 minutes." }
        guard (1...99).contains(rounds) else { return "Choose 1–99 rounds." }
        guard (0...10).contains(countdownSeconds) else { return "Countdown warning must be between 0 and 10 seconds." }
        guard totalDuration <= 10800 else { return "Keep the total workout under 3 hours." }
        return nil
    }
    var totalDuration: Int { phases.reduce(0) { $0 + $1.duration } }
    var timedDuration: Int { phases.filter { $0.exerciseID == nil }.reduce(0) { $0 + $1.duration } }
    var workDuration: Int { phases.filter { $0.kind == .work && $0.exerciseID == nil }.reduce(0) { $0 + $1.duration } }

    var phases: [WorkoutPhase] {
        var result: [WorkoutPhase] = []
        func add(_ blocks: [TimerBlock], round: Int, following: [TimerBlock]) {
            for (index, block) in blocks.enumerated() where block.seconds > 0 || block.kind == .exercise {
                if block.kind == .stretch {
                    for n in 0..<max(1, block.count) {
                        if n > 0 && block.gap > 0 {
                            result.append(WorkoutPhase(kind: .prepare, duration: block.gap, round: round, set: 0,
                                                       name: "Switch: \(Stretches.name(n))", isStretch: true))
                        }
                        result.append(WorkoutPhase(kind: .stretch, duration: block.seconds, round: round, set: 0,
                                                   name: Stretches.name(n), isStretch: true))
                    }
                    continue
                }
                var name = block.label
                if block.kind == .getReady {
                    let upcoming = Array(blocks.dropFirst(index + 1)) + following
                    let next = upcoming.first { ($0.kind != .getReady && $0.seconds > 0) || $0.kind == .exercise }
                    name = next.map { "Up next: \($0.kind == .stretch ? "Stretch" : $0.label)" } ?? "Get ready"
                }
                let duration = block.kind == .exercise ? 1 : block.duration
                result.append(WorkoutPhase(kind: block.kind.phase, duration: duration, round: round, set: 0,
                                           name: name, runWalk: trackPain && (block.kind == .warmup || block.kind == .rest),
                                           exerciseID: block.kind == .exercise ? block.id : nil))
            }
        }
        let total = max(1, rounds)
        add(before, round: 0, following: loop)
        for round in 1...total {
            var blocks = loop
            if round == total {
                // No trailing rest or get ready on the final round.
                while let last = blocks.last, last.kind == .rest || last.kind == .getReady { blocks.removeLast() }
            }
            add(blocks, round: round, following: round == total ? after : loop)
        }
        add(after, round: total, following: [])
        return result
    }

    static var presets: [Workout] {
        [
            Workout.simple(name: "Tabata", work: 20, rest: 10, rounds: 8),
            Workout.simple(name: "Classic HIIT", work: 40, rest: 20, rounds: 10, cooldown: 30),
            Workout(name: "Strength circuit", loop: [
                TimerBlock(.getReady, 5), TimerBlock(.work, 45, name: "Squats"), TimerBlock(.rest, 20),
                TimerBlock(.getReady, 5), TimerBlock(.work, 45, name: "Push-ups"), TimerBlock(.rest, 20),
                TimerBlock(.getReady, 5), TimerBlock(.work, 45, name: "Lunges"), TimerBlock(.rest, 20),
                TimerBlock(.getReady, 5), TimerBlock(.work, 45, name: "Plank"), TimerBlock(.rest, 90, name: "Recovery")
            ], after: [TimerBlock(.cooldown, 60)], rounds: 3),
            Workout(name: "Stretch · 10 min", loop: [TimerBlock.stretch], rounds: 1)
        ]
    }
}

struct WorkoutPhase: Equatable {
    let kind: PhaseKind
    let duration: Int
    let round: Int
    let set: Int
    let name: String
    var isStretch = false
    var runWalk = false
    var exerciseID: UUID? = nil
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
    /// Run walks count down in place. Regular work, rest and recovery end silently;
    /// warm up and cool down use the countdown warning.
    static func lead(for phases: [WorkoutPhase], index: Int, warning: Int) -> Int {
        guard phases.indices.contains(index) else { return 0 }
        let phase = phases[index]
        // Stretching stays quiet: one tone when a stretch starts, no countdown.
        if phase.isStretch { return 0 }
        if phase.kind == .prepare { return min(10, phase.duration) }
        let next = phases.indices.contains(index + 1) ? phases[index + 1] : nil
        if phase.runWalk && next?.kind == .work { return min(5, phase.duration) }
        if phase.kind == .work || phase.kind == .rest || phase.kind == .recover { return 0 }
        return warning
    }

    static func seconds(duration: Int, lead: Int) -> [Int] {
        let count = min(max(0, min(10, lead)), max(0, duration - 1))
        guard count > 0 else { return [] }
        return Array(stride(from: count, through: 1, by: -1))
    }
}

