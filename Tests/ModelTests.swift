import XCTest
@testable import Interval

final class TimelineTests: XCTestCase {
    func testDefaultLoopIsGetReadyWorkRest() {
        let w = Workout(rounds: 3)
        XCTAssertEqual(w.loop.map(\.kind), [.getReady, .work, .rest])
        XCTAssertEqual(w.phases.map(\.kind), [.prepare, .work, .rest, .prepare, .work, .rest, .prepare, .work],
                       "The last rest is skipped")
        XCTAssertEqual(w.phases[0].name, "Up next: Work")
        XCTAssertEqual(w.totalDuration, 3 * 5 + 3 * 30 + 2 * 15)
        XCTAssertEqual(w.phases.map(\.round), [1, 1, 1, 2, 2, 2, 3, 3])
    }
    func testBeforeAndAfterBlocksRunOnce() {
        let w = Workout(before: [TimerBlock(.warmup, 60)], loop: [TimerBlock(.work, 10), TimerBlock(.getReady, 5)],
                        after: [TimerBlock(.cooldown, 30)], rounds: 2)
        XCTAssertEqual(w.phases.map(\.kind), [.warmup, .work, .prepare, .work, .cooldown])
        XCTAssertNil(w.validationMessage)
    }
    func testStretchBlockExpands() {
        let w = Workout(loop: [TimerBlock.stretch], rounds: 1)
        XCTAssertEqual(w.phases.count, 19)
        XCTAssertEqual(w.phases.filter { $0.kind == .stretch }.count, 10)
        XCTAssertTrue(w.phases.allSatisfy(\.isStretch))
        XCTAssertEqual(w.totalDuration, 10 * 60 + 9 * 5)
        XCTAssertEqual(TimerBlock.stretch.duration, 645)
        XCTAssertEqual(w.phases[0].name, "Hip flexors · left")
        XCTAssertEqual(w.phases[1].name, "Switch: Hip flexors · right")
        XCTAssertEqual(CountdownSchedule.lead(for: w.phases, index: 1, warning: 3), 0, "No beeps while switching")
        XCTAssertEqual(CountdownSchedule.lead(for: w.phases, index: 0, warning: 3), 0, "No beeps at the end of a stretch")
    }
    func testBeepsPerPhase() {
        let w = Workout(loop: [TimerBlock(.getReady, 5), TimerBlock(.work, 30), TimerBlock(.getReady, 5), TimerBlock(.rest, 20)],
                        rounds: 2)
        let p = w.phases
        XCTAssertEqual(p.map(\.kind), [.prepare, .work, .prepare, .rest, .prepare, .work])
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 0, warning: 3), 5, "Get ready beeps every second")
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 1, warning: 3), 0, "No end-of-work beeps")
        let plain = Workout(loop: [TimerBlock(.work, 30), TimerBlock(.rest, 20)], rounds: 2).phases
        XCTAssertEqual(CountdownSchedule.lead(for: plain, index: 0, warning: 5), 0, "Work never beeps at its end")
        XCTAssertEqual(CountdownSchedule.lead(for: plain, index: 1, warning: 5), 0, "Rest ends quietly too")
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 3, warning: 3), 0, "No end-of-rest beeps")
        XCTAssertEqual(p[2].name, "Up next: Rest")
        XCTAssertEqual(CountdownSchedule.seconds(duration: 5, lead: 5), [4, 3, 2, 1])
    }
    func testExactBoundaries() {
        let w = Workout.simple(getReady: 3, work: 10, rest: 5, rounds: 2)
        let p = w.phases
        XCTAssertEqual(TimelineSnapshot.at(0, phases: p).remaining, 5)
        XCTAssertEqual(TimelineSnapshot.at(4.1, phases: p).remaining, 1)
        XCTAssertEqual(TimelineSnapshot.at(5, phases: p).index, 1)
        XCTAssertEqual(TimelineSnapshot.at(15, phases: p).index, 2)
        XCTAssertEqual(TimelineSnapshot.at(20, phases: p).index, 3)
        XCTAssertTrue(TimelineSnapshot.at(35, phases: p).finished)
        XCTAssertEqual(TimelineSnapshot.at(-5, phases: p).progress, 0)
    }
    func testValidationAndPersistence() throws {
        var w = Workout(loop: [TimerBlock(.work, 20, name: "Squats"), TimerBlock(.rest, 10)], rounds: 4)
        XCTAssertEqual(w.phases.first?.name, "Squats")
        XCTAssertEqual(try JSONDecoder().decode(Workout.self, from: JSONEncoder().encode(w)), w)
        w.loop = [TimerBlock(.getReady, 5)]
        XCTAssertNotNil(w.validationMessage)
        w.loop = [TimerBlock(.work, 3600)]
        w.rounds = 99
        XCTAssertNotNil(w.validationMessage)
    }
    func testOldTimersMigrateToBlocks() throws {
        let v1 = #"{"name":"Old","prepare":15,"work":45,"rest":20,"rounds":4,"sets":3,"recovery":90,"cooldown":60,"exercises":["Squats","Push-ups"],"countdownSeconds":5}"#
        let a = try JSONDecoder().decode(Workout.self, from: Data(v1.utf8))
        XCTAssertEqual(a.loop.map(\.kind), [.getReady, .work, .rest, .getReady, .work, .rest])
        XCTAssertEqual(a.loop.map(\.name), ["", "Squats", "", "", "Push-ups", "Recovery"])
        XCTAssertEqual(a.loop[0].seconds, 15)
        XCTAssertEqual(a.rounds, 3)
        XCTAssertEqual(a.after.first?.seconds, 60)
        XCTAssertEqual(a.countdownSeconds, 5)
        let v2 = #"{"name":"Run","warmup":300,"getReady":10,"switchTime":5,"work":60,"rest":120,"rounds":5,"sets":1,"recovery":0,"cooldown":300,"workName":"Run · 8 km/h","trackPain":true}"#
        let b = try JSONDecoder().decode(Workout.self, from: Data(v2.utf8))
        XCTAssertEqual(b.before.first?.seconds, 300)
        XCTAssertEqual(b.loop.map(\.kind), [.getReady, .work, .rest])
        XCTAssertEqual(b.loop[0].seconds, 5)
        XCTAssertEqual(b.loop[1].name, "Run · 8 km/h")
        XCTAssertEqual(b.rounds, 5)
        XCTAssertTrue(b.trackPain)
    }
    func testPresetsAreValid() {
        for w in Workout.presets {
            XCTAssertNil(w.validationMessage, w.name)
            XCTAssertEqual(w.phases.reduce(0) { $0 + $1.duration }, w.totalDuration)
        }
        for step in RunPlan.steps { XCTAssertNil(step.workout.validationMessage, step.id) }
    }
    func testThreeOrFiveSecondCountdownAndShortIntervals() {
        XCTAssertEqual(CountdownSchedule.seconds(duration: 10, lead: 3), [3, 2, 1])
        XCTAssertEqual(CountdownSchedule.seconds(duration: 10, lead: 5), [5, 4, 3, 2, 1])
        XCTAssertEqual(CountdownSchedule.seconds(duration: 2, lead: 5), [1])
        XCTAssertEqual(CountdownSchedule.seconds(duration: 1, lead: 5), [])
        XCTAssertEqual(CountdownSchedule.seconds(duration: 10, lead: 0), [])
    }
    func testFavoritesKeepIndependentCountdownPreferences() throws {
        var a = Workout(name: "Short warm-up")
        a.countdownSeconds = 3
        var b = Workout(name: "Long warning")
        b.countdownSeconds = 5
        let decoded = try JSONDecoder().decode([Workout].self, from: JSONEncoder().encode([a, b]))
        XCTAssertEqual(decoded.map(\.countdownSeconds), [3, 5])
        XCTAssertNotEqual(decoded[0].id, decoded[1].id)
    }
    func testFormats() {
        XCTAssertEqual(clockText(5), "00:05")
        XCTAssertEqual(clockText(65), "01:05")
        XCTAssertEqual(clockText(3601), "1:00:01")
        XCTAssertEqual(minutesText(2700), "45 min")
        XCTAssertEqual(minutesText(3900), "1 h 05 min")
        XCTAssertEqual(formatKg(22.5), "22.5")
        XCTAssertEqual(formatKg(100), "100")
        XCTAssertEqual(WeightKind.perHand.format(14), "14 kg p/h")
        XCTAssertEqual(WeightKind.added.format(10), "+10 kg")
    }
}

final class TrainingModelTests: XCTestCase {
    func testStarterRoutinesMatchThePlan() throws {
        let routines = Routine.starters
        XCTAssertEqual(routines.map(\.name), ["A · Legs", "B · Push", "C · Pull", "Back day"])
        XCTAssertEqual(routines.map(\.exercises.count), [5, 6, 6, 6])
        XCTAssertEqual(ExerciseLibrary.all.first { $0.name == "Delts machine" }?.weight, 35)
        XCTAssertEqual(ExerciseLibrary.all.first { $0.name == "Delts machine" }?.group, .shoulders)
        XCTAssertEqual(ExerciseLibrary.all.first { $0.name == "Incline bench press" }?.weight, 20)
        XCTAssertEqual(ExerciseLibrary.all.first { $0.name == "Incline bench press" }?.group, .chest)
        XCTAssertFalse(routines[0].exercises.contains { $0.name == "Leg press" })
        XCTAssertEqual(routines[0].exercises.first?.name, "Leg extension")
        let legs = routines[0]
        let ext = try XCTUnwrap(legs.exercises.first { $0.name == "Leg extension" })
        XCTAssertEqual(ext.weight(at: .regular), 65)
        XCTAssertEqual(ext.weight(at: .lijnbaan), 55)
        let abduction = try XCTUnwrap(legs.exercises.first { $0.name == "Hip abduction" })
        XCTAssertEqual(abduction.weight(at: .lijnbaan), 70, "Falls back to the regular weight")
        for routine in routines {
            XCTAssertEqual(routine.rehab.map(\.name), ["Ankle inversion (cable)", "Single-leg calf raise", "Single-leg squat"])
        }
        let bench = try XCTUnwrap(routines[1].exercises.first)
        XCTAssertEqual(bench.reps, 8)
        XCTAssertEqual(bench.rest, 90)
        XCTAssertEqual(bench.altName, "Chest press machine")
    }
    func testSuggestedRest() {
        XCTAssertEqual(Exercise.suggestedRest(reps: 8), 90)
        XCTAssertEqual(Exercise.suggestedRest(reps: 10), 75)
        XCTAssertEqual(Exercise.suggestedRest(reps: 12), 60)
    }
    func testEstimateGrowsWithExercises() {
        let routine = Routine.starters[0]
        let four = routine.exercises.prefix(4).map { PlannedExercise(exercise: $0) }
        let six = routine.exercises.map { PlannedExercise(exercise: $0) }
        let shortEstimate = GymPlan.estimate(Array(four), getReady: 10)
        let fullEstimate = GymPlan.estimate(six, getReady: 10)
        XCTAssertGreaterThan(fullEstimate, shortEstimate)
        // One exercise, 3 × 10 with 75 s rest: 3 × 45 + 2 × (75 + 10) = 305 s
        XCTAssertEqual(GymPlan.estimate([PlannedExercise(exercise: Exercise(name: "X", weight: 1, reps: 10))],
                                        getReady: 10), 305)
    }
    func testWeightSettingPerGymAndAlternative() {
        var e = Exercise(name: "Hip adduction", weight: 40, lbWeight: 25, altName: "Cable adduction", altWeight: 10)
        e.setWeight(42.5, at: .regular)
        e.setWeight(27.5, at: .lijnbaan)
        e.setWeight(12, at: .regular, alternative: true)
        XCTAssertEqual(e.weight, 42.5)
        XCTAssertEqual(e.lbWeight, 27.5)
        XCTAssertEqual(e.altWeight, 12)
        XCTAssertEqual(e.displayName(alternative: true), "Cable adduction")
    }
    func testProgressionSuggestion() {
        let ex = Exercise(name: "Leg press", weight: 100, reps: 10)
        let item = PlannedExercise(exercise: ex)
        let high = ExerciseLog(exerciseID: ex.id, name: ex.name, kind: .total, sets: [SetLog(reps: 10, weight: 100), SetLog(reps: 12, weight: 100)])
        let low = ExerciseLog(exerciseID: ex.id, name: ex.name, kind: .total, sets: [SetLog(reps: 11, weight: 100)])
        XCTAssertEqual(Progression.suggestions(for: [item], logs: [high]).first?.to, 102.5)
        XCTAssertTrue(Progression.suggestions(for: [item], logs: [low]).isEmpty)
        let twelve = Exercise(name: "Lateral raise", weight: 6, kind: .perHand, reps: 12)
        XCTAssertEqual(twelve.increaseThreshold, 14)
        XCTAssertEqual(twelve.increment, 1)
    }
    func testHistoryAndCodableRoundTrip() throws {
        let id = UUID()
        let older = SessionLog(date: Date(timeIntervalSince1970: 0), kind: .gym, title: "A", gym: .regular, duration: 100,
                               exercises: [ExerciseLog(exerciseID: id, name: "Leg press", kind: .total, sets: [SetLog(reps: 10, weight: 100)])])
        let newer = SessionLog(date: Date(timeIntervalSince1970: 86400), kind: .gym, title: "A", gym: .regular, duration: 100,
                               exercises: [ExerciseLog(exerciseID: id, name: "Leg press", kind: .total, sets: [SetLog(reps: 10, weight: 102.5)])])
        let points = Progression.history(of: "Leg press", in: [newer, older])
        XCTAssertEqual(points.map(\.weight), [100, 102.5])
        XCTAssertEqual(newer.volume, 1025)
        let run = SessionLog(date: Date(), kind: .run, title: "Run session 2", duration: 1500,
                             pain: PainCheck(lastInterval: 1, rightAfter: 1))
        let data = try JSONEncoder().encode([older, run])
        let decoded = try JSONDecoder().decode([SessionLog].self, from: data)
        XCTAssertEqual(decoded, [older, run])
        XCTAssertEqual(decoded[1].pain?.worst, 1)
        XCTAssertFalse(decoded[1].pain?.isComplete ?? true)
        let original = Routine.starters
        let routines = try JSONDecoder().decode([Routine].self, from: JSONEncoder().encode(original))
        XCTAssertEqual(routines, original)
    }
}

final class LibraryAndRunTests: XCTestCase {
    func testLibraryGroupsAndShuffle() throws {
        XCTAssertEqual(ExerciseLibrary.group(of: "Leg press"), .legs)
        XCTAssertEqual(ExerciseLibrary.group(of: "Seated rear delt fly"), .shoulders)
        for group in MuscleGroup.allCases { XCTAssertGreaterThanOrEqual(ExerciseLibrary.exercises(in: group).count, 5, group.rawValue) }
        let routine = Routine.starters[1]
        let bench = try XCTUnwrap(routine.exercises.first)
        XCTAssertEqual(bench.group, .chest)
        let names = Set(routine.exercises.map(\.name))
        for _ in 0..<30 {
            let new = try XCTUnwrap(ExerciseLibrary.shuffle(bench, excluding: names))
            XCTAssertEqual(new.group, .chest)
            XCTAssertFalse(names.contains(new.name))
            XCTAssertNotEqual(new.id, bench.id)
        }
        var kept = bench
        kept.weight = 40
        let back = ExerciseLibrary.shuffle(Exercise(name: "Cable fly", weight: 0, group: .chest),
                                           excluding: [], remembered: ["barbell bench press": kept], pick: { _ in 0 })
        XCTAssertEqual(back?.name, "Barbell bench press")
        XCTAssertEqual(back?.weight, 40)
        XCTAssertNil(ExerciseLibrary.shuffle(Exercise(name: "Ankle inversion (cable)", weight: 7.5), excluding: []))
        let ext = Exercise(name: "Leg extension", weight: 65)
        for _ in 0..<40 {
            let pick = try XCTUnwrap(ExerciseLibrary.shuffle(ext, excluding: []))
            XCTAssertFalse(ExerciseLibrary.notYet.contains(pick.name.lowercased()), pick.name)
        }
    }
    func testRunPlanAndVerdicts() throws {
        XCTAssertEqual(RunPlan.steps.count, 13)
        let first = RunPlan.steps[0].workout
        XCTAssertEqual(first.phases.filter { $0.kind == .work }.count, 5)
        XCTAssertEqual(first.phases.filter { $0.kind == .rest }.count, 4)
        XCTAssertEqual(first.phases.first?.name, "Walk · 5 km/h")
        XCTAssertEqual(first.phases.last?.name, "Walk · 4.5 km/h")
        XCTAssertEqual(RunPlan.steps.last?.workout.phases.first { $0.kind == .work }?.duration, 1500)
        XCTAssertNil(RunPlan.verdict(for: PainCheck(lastInterval: 1, rightAfter: 1)))
        XCTAssertEqual(RunPlan.verdict(for: PainCheck(lastInterval: 2, rightAfter: 1, onWaking: 1)), .green)
        XCTAssertEqual(RunPlan.verdict(for: PainCheck(lastInterval: 1, rightAfter: 1, onWaking: 2)), .orange)
        XCTAssertEqual(RunPlan.verdict(for: PainCheck(lastInterval: 3, rightAfter: 1, onWaking: 0)), .orange)
        XCTAssertEqual(RunPlan.verdict(for: PainCheck(lastInterval: 1, rightAfter: 1, onWaking: 1, hourLater: 3)), .red)
        XCTAssertEqual(RunPlan.nextIndex(from: 3, verdict: .green), 4)
        XCTAssertEqual(RunPlan.nextIndex(from: 3, verdict: .orange), 3)
        XCTAssertEqual(RunPlan.nextIndex(from: 0, verdict: .red), 0)
        XCTAssertEqual(RunPlan.nextIndex(from: 12, verdict: .green), 12)
    }
}

final class RehabMigrationTests: XCTestCase {
    func testOldRoutinesGetAnkleRehabAndLoseLegPress() {
        var old = Routine(name: "A · Legs", subtitle: "", exercises: [
            Exercise(name: "Leg press", weight: 100), Exercise(name: "Leg extension", weight: 67.5),
            Exercise(name: "Hip abduction", weight: 70)
        ], rehab: [Exercise(name: "Cable inversion", weight: 8.5, sets: 3, reps: 8),
                   Exercise(name: "Short-foot (5 s hold)", weight: 0, kind: .bodyweight)])
        let pull = Routine(name: "C · Pull", subtitle: "", exercises: [Exercise(name: "Lat pulldown", weight: 60)],
                           rehab: [Exercise(name: "Pulley", weight: 5), Exercise(name: "Reverse tennis", weight: 2.5)])
        old.transition = 150
        let migrated = Routine.migrateToAnkleRehab([old, pull])
        XCTAssertEqual(migrated[0].exercises.map(\.name), ["Leg extension", "Hip abduction"])
        XCTAssertEqual(migrated[0].exercises.first?.weight, 67.5)
        XCTAssertEqual(migrated[0].rehab.map(\.name), ["Ankle inversion (cable)", "Single-leg calf raise", "Single-leg squat"])
        XCTAssertEqual(migrated[0].rehab.first?.weight, 8.5, "Keeps your inversion weight")
        XCTAssertEqual(migrated[0].transition, 150)
        XCTAssertEqual(migrated[1].rehab.map(\.name), ["Ankle inversion (cable)", "Single-leg calf raise", "Single-leg squat"])
    }
}


final class PushExtrasTests: XCTestCase {
    func testPushBackToSixAndExtrasInShuffle() throws {
        let eight = Routine(name: "B · Push", subtitle: "", exercises: [
            "Barbell bench press", "Incline bench press", "Incline dumbbell press", "Seated dumbbell press",
            "Delts machine", "Lateral raise", "Pec fly machine", "Rope pushdown"
        ].map { Exercise(name: $0, weight: 10, reps: 8) })
        let trimmed = Routine.trimPushToSix([eight])[0]
        XCTAssertEqual(trimmed.exercises.map(\.name), ["Barbell bench press", "Incline dumbbell press", "Seated dumbbell press",
                                                        "Lateral raise", "Pec fly machine", "Rope pushdown"])
        let six = Routine.starters[1]
        XCTAssertEqual(Routine.trimPushToSix([six])[0], six, "A routine of 6 is left alone")
        let lateral = try XCTUnwrap(six.exercises.first { $0.name == "Lateral raise" })
        var seen = Set<String>()
        for i in 0..<12 {
            if let pick = ExerciseLibrary.shuffle(lateral, excluding: Set(six.exercises.map(\.name)), pick: { _ in i }) {
                seen.insert(pick.name)
            }
        }
        XCTAssertTrue(seen.contains("Delts machine"))
        let bench = try XCTUnwrap(six.exercises.first)
        seen = []
        for i in 0..<12 {
            if let pick = ExerciseLibrary.shuffle(bench, excluding: Set(six.exercises.map(\.name)), pick: { _ in i }) {
                seen.insert(pick.name)
            }
        }
        XCTAssertTrue(seen.contains("Incline bench press"))
    }
}

final class AchievementTests: XCTestCase {
    private func day(_ offset: Int, from base: Date = Date(timeIntervalSince1970: 1_765_000_000)) -> Date {
        base.addingTimeInterval(Double(offset) * 86_400)
    }
    private func gym(_ date: Date, _ entries: [(String, Double)]) -> SessionLog {
        SessionLog(date: date, kind: .gym, title: "A", gym: .regular, duration: 1800,
                   exercises: entries.map { ExerciseLog(exerciseID: UUID(), name: $0.0, kind: .total,
                                                        sets: [SetLog(reps: 8, weight: $0.1)]) })
    }

    func testRecordsStreakGoalAndMilestones() {
        let now = day(0)
        let lastWeek = gym(day(-7), [("Leg extension", 65), ("Hip abduction", 70)])
        let twoWeeks = gym(day(-14), [("Leg extension", 60)])
        let today = gym(now, [("Leg extension", 67.5), ("Hip abduction", 70), ("Glute bridge", 10)])
        let wins = Achievements.celebrations(for: today, previous: [twoWeeks, lastWeek], weeklyGoal: 1, now: now)
        let ids = wins.map(\.id)
        XCTAssertTrue(ids.contains("pr-Leg extension"), "Heavier than ever")
        XCTAssertFalse(ids.contains("pr-Hip abduction"), "Same weight is not a record")
        XCTAssertFalse(ids.contains("pr-Glute bridge"), "First time is not a record")
        XCTAssertTrue(ids.contains("goal"))
        XCTAssertTrue(ids.contains("streak"))
        XCTAssertEqual(Achievements.weekStreak([twoWeeks, lastWeek, today], now: now), 3)
        XCTAssertEqual(wins.first { $0.id == "streak" }?.title, "3 weeks in a row")
    }

    func testFirstSessionAndCounts() {
        let first = gym(day(0), [("Leg extension", 65)])
        XCTAssertTrue(Achievements.celebrations(for: first, previous: [], weeklyGoal: 3, now: day(0)).contains { $0.kind == .first })
        let four = (1...4).map { gym(day(-$0 * 8), [("Leg extension", 60)]) }
        let fifth = Achievements.celebrations(for: gym(day(0), [("Leg extension", 60)]), previous: four, weeklyGoal: 3, now: day(0))
        XCTAssertTrue(fifth.contains { $0.id == "count-5" })
    }

    func testStreakBreaksAndCountsFromLastWeek() {
        let now = day(0)
        XCTAssertEqual(Achievements.weekStreak([gym(day(-7), [])], now: now), 1, "Last week still counts")
        XCTAssertEqual(Achievements.weekStreak([gym(day(-21), [])], now: now), 0)
        XCTAssertEqual(Achievements.weekStreak([], now: now), 0)
    }

    func testVolumeMilestoneAndCheer() {
        let big = gym(day(-3), [("Leg extension", 1000)])  // 8 000 kg
        let today = gym(day(0), [("Leg extension", 300)])   // + 2 400 kg crosses 10 000
        XCTAssertTrue(Achievements.celebrations(for: today, previous: [big], weeklyGoal: 9, now: day(0)).contains { $0.id == "volume" })
        XCTAssertFalse(Achievements.cheer(-7).isEmpty)
        XCTAssertEqual(formatThousands(10_000), "10.000")
    }
}

final class ActivityTests: XCTestCase {
    func testClimbCountsOnceWithoutGymVolume() throws {
        let now = Date()
        let climb = SessionLog.bouldering(at: now, minutes: 70)
        let previous = (0..<3).map { _ in SessionLog(date: now, kind: .gym, title: "Gym", duration: 300) }
        XCTAssertEqual(climb.duration, 4200)
        XCTAssertEqual(climb.volume, 0)
        XCTAssertEqual(try JSONDecoder().decode(SessionLog.self, from: JSONEncoder().encode(climb)), climb)
        XCTAssertEqual(Achievements.sessionsThisWeek(previous + [climb], now: now), 4)
        let wins = Achievements.celebrations(for: climb, previous: previous, weeklyGoal: 4, now: now)
        XCTAssertTrue(wins.contains { $0.kind == .goal })
        XCTAssertTrue(wins.contains { $0.title.contains("bouldering") })
        let old = SessionLog.bouldering(at: Achievements.weekStart(now).addingTimeInterval(-60))
        XCTAssertEqual(Achievements.sessionsThisWeek([old], now: now), 0)
        XCTAssertFalse(Achievements.celebrations(for: old, previous: previous + [climb], weeklyGoal: 4, now: now).contains { $0.kind == .goal })
    }

    func testExerciseSearch() {
        let hits = ExerciseLibrary.search("  PRESS chest incl  ", excluding: ["incline bench press"])
        XCTAssertTrue(hits.contains { $0.name == "Incline barbell bench press" })
        XCTAssertFalse(hits.contains { $0.name == "Incline bench press" })
        XCTAssertTrue(ExerciseLibrary.search("leg press", excluding: []).isEmpty)
        XCTAssertTrue(ExerciseLibrary.matches("Single-leg calf raise", query: "calf single leg"))
    }
}

final class RunBridgeTests: XCTestCase {
    func testShortWalkStep() throws {
        let start = try XCTUnwrap(RunPlan.index(of: "p1-3"))
        let bridge = RunPlan.nextIndex(from: start, verdict: .green)
        let step = RunPlan.steps[bridge]
        XCTAssertEqual(step.id, "p1-4")
        XCTAssertEqual(step.phase, 1)
        XCTAssertEqual(step.workout.workDuration, 600)
        XCTAssertEqual(step.workout.phases.filter { $0.kind == .work }.map(\.duration), Array(repeating: 120, count: 5))
        XCTAssertEqual(step.workout.phases.filter { $0.kind == .rest }.map(\.duration), [60, 60, 60, 60])
        XCTAssertEqual(step.workout.phases.last?.kind, .cooldown)
        XCTAssertEqual(step.workout.totalDuration, 1440)
        XCTAssertNotEqual(step.workout.name, RunPlan.steps[start].workout.name)
        XCTAssertEqual(RunPlan.nextIndex(from: bridge, verdict: .red), start)
        XCTAssertEqual(RunPlan.nextIndex(from: bridge, verdict: .orange), bridge)
        XCTAssertEqual(RunPlan.steps[RunPlan.nextIndex(from: bridge, verdict: .green)].id, "p2-1")
    }
}

extension RunBridgeTests {
    func testOneMinuteWalksUntilContinuousRunning() {
        let intervals = RunPlan.steps.filter { $0.phase <= 2 }
        XCTAssertEqual(intervals.map { $0.workout.rounds }, [5, 5, 5, 5, 4, 3, 2, 2])
        for (index, step) in intervals.enumerated() {
            let walks = step.workout.phases.filter { $0.kind == .rest }
            XCTAssertEqual(walks.map(\.duration), Array(repeating: index < 3 ? 120 : 60,
                                                       count: step.workout.rounds - 1), step.id)
        }
        for step in RunPlan.steps where step.phase > 2 {
            XCTAssertFalse(step.workout.phases.contains { $0.kind == .rest })
        }
    }
}

extension ActivityTests {
    func testWeeklyRingCountsSessionsWhileCalendarCountsDays() {
        let now = Date()
        let old = Achievements.weekStart(now).addingTimeInterval(-1)
        let logs = [SessionLog.bouldering(at: now), SessionLog.bouldering(at: now),
                    SessionLog.bouldering(at: old), SessionLog.bouldering(at: now.addingTimeInterval(3600))]
        XCTAssertEqual(Achievements.sessionsThisWeek(logs, now: now), 2)
        XCTAssertEqual(Achievements.activeDays(logs, now: now), [Achievements.calendar.startOfDay(for: now)])
    }
}

final class ExerciseTechniqueTests: XCTestCase {
    func testBuiltInExercisesHaveTechnique() {
        let exercises = ExerciseLibrary.all + Routine.ankleRehab
        for exercise in exercises {
            XCTAssertNotNil(ExerciseTechnique.forExercise(exercise.name), exercise.name)
        }
        XCTAssertNil(ExerciseTechnique.forExercise("My custom movement"))
    }
}

final class RunWalkAndRoutineTests: XCTestCase {
    func testAllRunCountdownsAreInsideTheWalk() {
        for step in RunPlan.steps {
            let phases = step.workout.phases
            XCTAssertFalse(phases.contains { $0.kind == .prepare },step.id)
            XCTAssertEqual(phases.first?.duration,300)
            XCTAssertEqual(phases.last?.duration,300)
            for i in phases.indices where phases[i].kind == .work {
                XCTAssertTrue(phases[i-1].runWalk)
                XCTAssertEqual(CountdownSchedule.lead(for: phases,index: i-1,warning: 0),5)
                XCTAssertEqual(CountdownSchedule.lead(for: phases,index: i,warning: 5),0)
            }
        }
        let phases = RunPlan.steps[3].workout.phases
        XCTAssertEqual(TimelineSnapshot.at(295,phases: phases).remaining,5)
        XCTAssertEqual(TimelineSnapshot.at(300,phases: phases).index,1)
        XCTAssertEqual(TimelineSnapshot.at(475,phases: phases).remaining,5)
        XCTAssertEqual(TimelineSnapshot.at(480,phases: phases).index,3)
    }

    func testCopiedRoutineIsIndependent() {
        let source = Routine.starters[0]
        var copy = source.duplicate(existing: [source])
        let ids = Set((source.exercises + source.rehab).map(\.id))
        XCTAssertNotEqual(copy.id,source.id)
        XCTAssertTrue(ids.isDisjoint(with: (copy.exercises + copy.rehab).map(\.id)))
        XCTAssertEqual(copy.exercises.map(\.weight),source.exercises.map(\.weight))
        XCTAssertEqual(copy.rehab.map(\.reps),source.rehab.map(\.reps))
        copy.exercises[0].weight += 5
        XCTAssertNotEqual(copy.exercises[0].weight,source.exercises[0].weight)
        XCTAssertNotEqual(copy.name,source.duplicate(existing: [source,copy]).name)
    }

    func testMachineSearchAndExclusions() {
        let results = ExerciseLibrary.search("technogym 900 traction",excluding: [])
        XCTAssertTrue(results.isEmpty)
        XCTAssertTrue(ExerciseLibrary.search("Pure Strength Leg Press",excluding: []).isEmpty)
        XCTAssertTrue(ExerciseLibrary.search("technogym squat",excluding: []).isEmpty)
        XCTAssertTrue(ExerciseLibrary.search("Cable Station 8",excluding: []).isEmpty)
        XCTAssertTrue(Technogym.cardio.contains("Skillrow"))
        XCTAssertTrue(ExerciseLibrary.search("Skillrow",excluding: []).isEmpty)
        XCTAssertTrue(ExerciseLibrary.all.allSatisfy { Technogym.station($0.name) == nil })
        XCTAssertNotNil(ExerciseTechnique.forExercise("Selection 900 Vertical Traction"))
        XCTAssertTrue(ExerciseLibrary.search("technogym",excluding: []).isEmpty)
    }
}
