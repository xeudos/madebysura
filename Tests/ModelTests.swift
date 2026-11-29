import XCTest
@testable import Interval

final class TimelineTests: XCTestCase {
    func testGetReadyAtStartAndAfterEveryWork() {
        let w = Workout(name: "Test", warmup: 3, getReady: 2, switchTime: 4, work: 10, rest: 5, rounds: 2, sets: 2,
                        recovery: 9, cooldown: 4)
        XCTAssertEqual(w.phases.map(\.kind), [.warmup, .prepare, .work, .prepare, .rest, .work, .prepare, .recover,
                                              .work, .prepare, .rest, .work, .prepare, .cooldown])
        XCTAssertEqual(w.totalDuration, 84)
        XCTAssertEqual(w.phases.reduce(0) { $0 + $1.duration }, w.totalDuration)
        XCTAssertEqual(w.phases.filter { $0.kind == .work }.map(\.set), [1, 1, 2, 2])
        XCTAssertEqual(w.phases[1].name, "Up next: Work")
        XCTAssertEqual(w.phases[1].duration, 2)
        XCTAssertEqual(w.phases[3].name, "Up next: Rest")
        XCTAssertEqual(w.phases[3].duration, 4)
        XCTAssertEqual(Workout().getReady, 5)
        XCTAssertEqual(Workout().switchTime, 5)
    }
    func testBeepsPerPhase() {
        let w = Workout(getReady: 5, switchTime: 5, work: 30, rest: 20, rounds: 2, sets: 1, recovery: 0, cooldown: 0,
                        countdownSeconds: 3)
        let p = w.phases
        XCTAssertEqual(p.map(\.kind), [.prepare, .work, .prepare, .rest, .work])
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 0, warning: 3), 5, "Get ready beeps every second")
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 1, warning: 3), 0, "No end-of-work beeps before the block")
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 3, warning: 3), 3, "Rest keeps its beeps")
        XCTAssertEqual(CountdownSchedule.lead(for: p, index: 4, warning: 3), 3)
        XCTAssertEqual(CountdownSchedule.seconds(duration: 5, lead: 5), [4, 3, 2, 1])
        let noSwitch = Workout(getReady: 0, switchTime: 0, work: 30, rest: 20, rounds: 2, sets: 1, recovery: 0, cooldown: 0)
        XCTAssertEqual(noSwitch.phases.map(\.kind), [.work, .rest, .work])
        XCTAssertEqual(CountdownSchedule.lead(for: noSwitch.phases, index: 0, warning: 3), 3)
    }
    func testNoCooldownMeansNoTrailingGetReady() {
        let w = Workout(getReady: 5, work: 10, rest: 5, rounds: 1, sets: 1, recovery: 0, cooldown: 0)
        XCTAssertEqual(w.phases.map(\.kind), [.prepare, .work])
    }
    func testExactBoundariesAndLongWakeUp() {
        let w = Workout(getReady: 3, switchTime: 5, work: 10, rest: 5, rounds: 2, sets: 1, recovery: 0, cooldown: 0)
        let p = w.phases
        XCTAssertEqual(TimelineSnapshot.at(0, phases: p).remaining, 3)
        XCTAssertEqual(TimelineSnapshot.at(2.1, phases: p).remaining, 1)
        XCTAssertEqual(TimelineSnapshot.at(3, phases: p).index, 1)
        XCTAssertEqual(TimelineSnapshot.at(13, phases: p).index, 2)
        XCTAssertEqual(TimelineSnapshot.at(18, phases: p).index, 3)
        XCTAssertEqual(TimelineSnapshot.at(23, phases: p).index, 4)
        XCTAssertFalse(TimelineSnapshot.at(32.9, phases: p).finished)
        XCTAssertTrue(TimelineSnapshot.at(33, phases: p).finished)
        XCTAssertTrue(TimelineSnapshot.at(100000, phases: p).finished)
        XCTAssertEqual(TimelineSnapshot.at(-5, phases: p).progress, 0)
    }
    func testZeroOptionalPhasesAndSingleRound() {
        let w = Workout(getReady: 0, work: 1, rest: 0, rounds: 1, sets: 1, recovery: 0, cooldown: 0)
        XCTAssertEqual(w.phases.count, 1)
        XCTAssertEqual(w.totalDuration, 1)
        XCTAssertFalse(TimelineSnapshot.at(0.999, phases: w.phases).finished)
        XCTAssertTrue(TimelineSnapshot.at(1, phases: w.phases).finished)
    }
    func testNamesValidationAndPersistence() throws {
        var w = Workout(exercises: ["Squats", "  ", "Plank"])
        XCTAssertEqual(w.phases.filter { $0.kind == .work }.prefix(3).map(\.name), ["Squats", "Work", "Plank"])
        let encoded = try JSONEncoder().encode(w)
        XCTAssertEqual(try JSONDecoder().decode(Workout.self, from: encoded), w)
        w.work = 0
        XCTAssertNotNil(w.validationMessage)
        w.work = 3600
        w.rounds = 60
        XCTAssertNotNil(w.validationMessage)
    }
    func testOldFavoritesMigrate() throws {
        let short = #"{"id":"6E1D3B7A-6D1B-4C55-9B7B-1C2D3E4F5A6B","name":"Old","prepare":15,"work":45,"rest":20,"rounds":4,"sets":3,"recovery":90,"cooldown":60,"exercises":["Squats"],"countdownSeconds":5}"#
        let a = try JSONDecoder().decode(Workout.self, from: Data(short.utf8))
        XCTAssertEqual(a.getReady, 15)
        XCTAssertEqual(a.switchTime, 5)
        XCTAssertEqual(a.warmup, 0)
        XCTAssertEqual(a.countdownSeconds, 5)
        XCTAssertEqual(a.exercises, ["Squats"])
        let long = #"{"name":"Run","prepare":300,"work":60,"rest":120,"rounds":5,"sets":1,"recovery":0,"cooldown":300}"#
        let b = try JSONDecoder().decode(Workout.self, from: Data(long.utf8))
        XCTAssertEqual(b.warmup, 300)
        XCTAssertEqual(b.getReady, 5)
        let v2 = #"{"name":"2.0","warmup":0,"getReady":10,"work":30,"rest":15,"rounds":8,"sets":1,"recovery":60,"cooldown":30}"#
        let c = try JSONDecoder().decode(Workout.self, from: Data(v2.utf8))
        XCTAssertEqual(c.getReady, 5)
        XCTAssertEqual(c.switchTime, 5)
    }
    func testRunSessionLabels() throws {
        let run = try XCTUnwrap(Workout.presets.first { $0.name == "Run session 2" })
        XCTAssertTrue(run.trackPain)
        XCTAssertEqual(run.phases.first?.name, "Walk · 5 km/h")
        XCTAssertEqual(run.phases.filter { $0.kind == .work }.count, 5)
        XCTAssertEqual(run.phases.filter { $0.kind == .rest }.count, 4)
        XCTAssertEqual(run.phases.filter { $0.kind == .prepare }.count, 6)
        XCTAssertEqual(run.phases[1].duration, 5)
        XCTAssertEqual(run.phases.last?.name, "Walk · 4.5 km/h")
    }
    func testDurationAccountingAcrossPresets() {
        for w in Workout.presets {
            XCTAssertNil(w.validationMessage)
            XCTAssertEqual(w.phases.reduce(0) { $0 + $1.duration }, w.totalDuration)
            XCTAssertEqual(w.phases.filter { $0.kind == .work }.reduce(0) { $0 + $1.duration }, w.workDuration)
        }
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
        for routine in routines { XCTAssertEqual(routine.exercises.count, 6, routine.name) }
        let legs = routines[0]
        let ext = try XCTUnwrap(legs.exercises.first { $0.name == "Leg extension" })
        XCTAssertEqual(ext.weight(at: .regular), 65)
        XCTAssertEqual(ext.weight(at: .lijnbaan), 55)
        let press = try XCTUnwrap(legs.exercises.first { $0.name == "Leg press" })
        XCTAssertEqual(press.weight(at: .lijnbaan), 100, "Falls back to the regular weight")
        XCTAssertEqual(routines[2].rehab.map(\.name), ["Pulley", "Reverse tennis"])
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
        let shortEstimate = GymPlan.estimate(Array(four), getReady: 10, transition: 120)
        let fullEstimate = GymPlan.estimate(six, getReady: 10, transition: 120)
        XCTAssertGreaterThan(fullEstimate, shortEstimate)
        // One exercise, 3 × 10 with 75 s rest: 3 × (10 + 45) + 2 × 75 = 315 s
        XCTAssertEqual(GymPlan.estimate([PlannedExercise(exercise: Exercise(name: "X", weight: 1, reps: 10))],
                                        getReady: 10, transition: 120), 315)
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
