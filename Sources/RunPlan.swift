import Foundation

/// One step in the return-to-running plan.
struct RunStep: Identifiable, Equatable {
    let id: String
    let phase: Int
    let title: String
    let detail: String
    let workout: Workout
}

enum RunVerdict: String, Equatable {
    case green, orange, red
    var title: String {
        switch self {
        case .green: return "Green · next step unlocked"
        case .orange: return "Orange · repeat this step"
        case .red: return "Red · one step back"
        }
    }
}

/// The plan from the rehab chat:
/// 1 build intervals (5×1 → 5×2 min), 2 longer intervals (4×3 → 3×5 → 2×8 → 2×10 min),
/// 3 continuous (15 → 20 → 25 min at 8 km/h), 4 speed (8 → 9 → 10 km/h for 25 min).
/// Every run: 5 min walking warm-up at 5 km/h, cool down at 4.5 km/h, incline 0%.
enum RunPlan {
    static let phaseNames = ["Build intervals", "Longer intervals", "Run continuously", "Add speed"]

    static func intervals(id: String, phase: Int, run: Int, walk: Int, rounds: Int, speed: Double = 8) -> RunStep {
        let runText = run % 60 == 0 ? "\(run / 60) min" : String(format: "%.1f min", Double(run) / 60)
        let walkText = walk % 60 == 0 ? "\(walk / 60) min" : String(format: "%.1f min", Double(walk) / 60)
        let workout = Workout(name: "Run · \(rounds) × \(runText) · \(walkText) walk",
            before: [TimerBlock(.warmup, 300, name: "Walk · 5 km/h")],
            loop: [TimerBlock(.getReady, 5), TimerBlock(.work, run, name: "Run · \(formatKg(speed)) km/h"),
                   TimerBlock(.rest, walk, name: "Walk · 5 km/h")],
            after: [TimerBlock(.cooldown, 300, name: "Walk · 4.5 km/h")],
            rounds: rounds, trackPain: true)
        return RunStep(id: id, phase: phase, title: "\(rounds) × \(runText) run",
                       detail: "\(formatKg(speed)) km/h · \(walkText) walk between", workout: workout)
    }

    static func continuous(id: String, phase: Int, minutes: Int, speed: Double) -> RunStep {
        let workout = Workout(name: "Run · \(minutes) min at \(formatKg(speed)) km/h",
            before: [TimerBlock(.warmup, 300, name: "Walk · 5 km/h")],
            loop: [TimerBlock(.getReady, 5), TimerBlock(.work, minutes * 60, name: "Run · \(formatKg(speed)) km/h")],
            after: [TimerBlock(.cooldown, 300, name: "Walk · 4.5 km/h")],
            rounds: 1, trackPain: true)
        return RunStep(id: id, phase: phase, title: "\(minutes) min continuous",
                       detail: "\(formatKg(speed)) km/h, no walking breaks", workout: workout)
    }

    static let steps: [RunStep] = [
        intervals(id: "p1-1", phase: 1, run: 60, walk: 120, rounds: 5),
        intervals(id: "p1-2", phase: 1, run: 90, walk: 120, rounds: 5),
        intervals(id: "p1-3", phase: 1, run: 120, walk: 120, rounds: 5),
        intervals(id: "p1-4", phase: 1, run: 120, walk: 60, rounds: 5),
        intervals(id: "p2-1", phase: 2, run: 180, walk: 120, rounds: 4),
        intervals(id: "p2-2", phase: 2, run: 300, walk: 120, rounds: 3),
        intervals(id: "p2-3", phase: 2, run: 480, walk: 90, rounds: 2),
        intervals(id: "p2-4", phase: 2, run: 600, walk: 90, rounds: 2),
        continuous(id: "p3-1", phase: 3, minutes: 15, speed: 8),
        continuous(id: "p3-2", phase: 3, minutes: 20, speed: 8),
        continuous(id: "p3-3", phase: 3, minutes: 25, speed: 8),
        continuous(id: "p4-1", phase: 4, minutes: 25, speed: 9),
        continuous(id: "p4-2", phase: 4, minutes: 25, speed: 10)
    ]

    static func index(of id: String) -> Int? { steps.firstIndex { $0.id == id } }

    /// Needs the morning score. During the run: up to 2 is fine, 3 means stop running.
    /// The morning after: 0–1 is green, 2 is a warning, 3+ is too much.
    static func verdict(for pain: PainCheck) -> RunVerdict? {
        guard let waking = pain.onWaking else { return nil }
        let during = max(pain.lastInterval ?? 0, pain.rightAfter ?? 0)
        let morning = max(waking, pain.hourLater ?? 0)
        if during >= 4 || morning >= 3 { return .red }
        if during >= 3 || morning >= 2 { return .orange }
        return .green
    }

    static func nextIndex(from index: Int, verdict: RunVerdict) -> Int {
        switch verdict {
        case .green: return min(steps.count - 1, index + 1)
        case .orange: return index
        case .red: return max(0, index - 1)
        }
    }
}
