import XCTest
import UIKit
@testable import Interval

final class PreferencesTests: XCTestCase {
    func testAppearanceAndFavoritesPersistWithoutCreatingHistory() async throws {
        let suite = "IntervalTests.\(UUID().uuidString)"
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: directory)
        }
        try await MainActor.run {
            let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
            preferences.set(3, forKey: "weeklyGoal.v1")
            let first = WorkoutStore(defaults: preferences, storageFolder: directory)
            XCTAssertEqual(first.weeklyGoal, 4)
            first.weeklyGoal = 5
            XCTAssertEqual(first.appearance, .dark)
            first.appearance = .light
            first.draft.name = "Five-second favorite"
            first.countdownSeconds = 5
            first.savePreset()
            let second = WorkoutStore(defaults: preferences, storageFolder: directory)
            XCTAssertEqual(second.weeklyGoal, 5)
            XCTAssertEqual(second.appearance, .light)
            XCTAssertEqual(second.draft.countdownSeconds, 5)
            XCTAssertEqual(second.presets.last?.name, "Five-second favorite")
            XCTAssertEqual(second.presets.last?.countdownSeconds, 5)
            second.appearance = .system
            XCTAssertEqual(WorkoutStore(defaults: preferences, storageFolder: directory).appearance, .system)
        }
    }
}

final class FavoriteEditingTests: XCTestCase {
    func testUpdatingAndDuplicatingPreservesIndependentTimers() async throws {
        let suite = "favorites.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { UserDefaults.standard.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let original = store.presets[0]
            XCTAssertTrue(store.presets.contains { $0.name == "Stretch · 10 min" })
            XCTAssertFalse(store.presets.contains { $0.trackPain })
            store.draft = original
            store.draft.rounds = 42
            store.updateFavorite()
            XCTAssertEqual(store.presets[0].id, original.id)
            XCTAssertEqual(store.presets[0].rounds, 42)
            store.duplicateFavorite(store.presets[0])
            XCTAssertNotEqual(store.presets.last?.id, original.id)
            XCTAssertEqual(store.presets.last?.rounds, 42)
        }
    }
}

final class InstantSkipTests: XCTestCase {
    func testSkipMovesOnImmediately() async throws {
        let session = await MainActor.run {
            WorkoutSession(workout: Workout(loop: [TimerBlock(.work, 30), TimerBlock(.rest, 10)], rounds: 3),
                cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        }
        await session.start()
        await MainActor.run {
            XCTAssertEqual(session.snapshot.index, 0)
            session.requestSkip()
            XCTAssertEqual(session.snapshot.index, 1)
            XCTAssertTrue(session.running)
            session.requestSkip()
            XCTAssertEqual(session.snapshot.index, 2)
            session.end()
        }
    }
}

final class GymStoreTests: XCTestCase {
    func testRegularWeightsPersistWithLegacyGymSetting() async throws {
        let suite = "gym.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { UserDefaults.standard.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defaults.set("Lijnbaan", forKey: "gym.v1")
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let legs = try XCTUnwrap(store.routines.first)
            let extensionID = try XCTUnwrap(legs.exercises.first { $0.name == "Leg extension" }?.id)
            store.setWeight(67.5, for: extensionID, alternative: false)
            store.hiddenExercises.insert("leg extension")
            let reopened = WorkoutStore(defaults: defaults, storageFolder: folder)
            let saved = try XCTUnwrap(reopened.exercise(extensionID))
            XCTAssertEqual(saved.weight, 67.5)
            XCTAssertEqual(saved.lbWeight, 55)
            XCTAssertEqual(reopened.hiddenExercises, ["leg extension"])
        }
    }
}

final class GymSessionTests: XCTestCase {
    func testSetRestGetReadyFlowAndLog() async throws {
        let items = [PlannedExercise(exercise: Exercise(name: "Leg press", weight: 100, sets: 2, reps: 10, rest: 60)),
                     PlannedExercise(exercise: Exercise(name: "Glute bridge", weight: 10, kind: .added, sets: 1, reps: 10, rest: 60))]
        await MainActor.run {
            let session = GymSession(title: "A", items: items, gym: .regular, getReady: 10,
                                     cue: .off, countdownSeconds: 3, haptics: false, awake: false)
            session.start()
            XCTAssertEqual(session.step, .chooseNext(after: -1), "Pick the first exercise yourself")
            XCTAssertEqual(session.remainingChoices, [0, 1])
            session.chooseNext(0)
            XCTAssertEqual(session.step, .lift(item: 0, set: 1))
            session.pause()
            session.finishSet()
            XCTAssertEqual(session.doneSets, 0)
            session.resume()
            session.changeWeight(0, by: 2.5)
            session.finishSet()
            XCTAssertEqual(session.step, .rest(item: 0, set: 1))
            XCTAssertEqual(session.stepDuration, 60)
            session.setReps(12, item: 0, set: 1)
            session.skip()
            XCTAssertEqual(session.step, .getReady(item: 0, set: 2))
            session.skip()
            session.finishSet()
            XCTAssertEqual(session.step, .chooseNext(after: 0))
            XCTAssertFalse(session.running)
            session.chooseNext(1)
            XCTAssertEqual(session.step, .lift(item: 1, set: 1))
            session.finishSet()
            XCTAssertEqual(session.step, .done)
            session.adjustLoggedWeight(0, by: -5)
            let log = session.log
            XCTAssertEqual(log?.exercises.count, 2)
            XCTAssertEqual(log?.exercises.first?.sets.map(\.weight), [97.5, 97.5], "Summary can fix the weight")
            XCTAssertEqual(log?.exercises.first?.sets.map(\.reps), [12, 10])
            session.end()
        }
    }
}

final class StretchAndRunStoreTests: XCTestCase {
    func testSkipStretchJumpsPastAllStretches() async throws {
        var workout = Workout(loop: [TimerBlock(.work, 30)], rounds: 1)
        workout.before = [TimerBlock.stretch]
        let session = await MainActor.run {
            WorkoutSession(workout: workout, cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        }
        await session.start()
        await MainActor.run {
            XCTAssertTrue(session.inStretch)
            session.requestSkip()
            XCTAssertTrue(session.inStretch, "A normal skip only moves one stretch")
            session.skipStretch()
            XCTAssertFalse(session.inStretch)
            XCTAssertEqual(session.phase?.kind, .work)
            session.end()
        }
    }
    func testMorningScoreMovesThePlanOnce() async throws {
        let suite = "run.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { UserDefaults.standard.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            XCTAssertEqual(store.runStepID, "p1-2")
            let log = SessionLog(date: Date(), kind: .run, title: "Run", duration: 1500,
                                 pain: PainCheck(lastInterval: 1, rightAfter: 1), runStepID: "p1-2")
            store.add(log)
            XCTAssertEqual(store.pendingMorningRun?.id, log.id)
            let verdict = store.updatePain(PainCheck(lastInterval: 1, rightAfter: 1, onWaking: 0, hourLater: 0), for: log.id)
            XCTAssertEqual(verdict, .green)
            XCTAssertEqual(store.runStepID, "p1-3")
            store.updatePain(PainCheck(lastInterval: 1, rightAfter: 1, onWaking: 0, hourLater: 0), for: log.id)
            XCTAssertEqual(store.runStepID, "p1-3", "A run only moves the plan once")
            XCTAssertNil(store.pendingMorningRun)
        }
    }
    func testShuffleRemembersWeights() async throws {
        let suite = "shuffle.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { UserDefaults.standard.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let routine = try XCTUnwrap(store.routines.first)
            let press = try XCTUnwrap(routine.exercises.first)
            let new = try XCTUnwrap(store.shuffle(press.id, in: routine.id))
            XCTAssertEqual(new.group, .legs)
            XCTAssertNotEqual(new.name, press.name)
            XCTAssertEqual(store.remembered["leg extension"]?.weight, 65)
            XCTAssertEqual(store.routines.first?.exercises.count, 5)
            XCTAssertNotEqual(new.name, "Leg press")
        }
    }
}


final class UntimedExerciseTests: XCTestCase {
    @MainActor
    func testExerciseWaitsForManualCompletionAndLogsOneSet() async {
        let workout = Workout(loop: [TimerBlock(.exercise, name: "Squats"), TimerBlock(.work, 30)], rounds: 1)
        let session = WorkoutSession(workout: workout, cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        await session.start()
        XCTAssertTrue(session.waitingForExercise)
        XCTAssertFalse(session.running)
        session.refresh()
        XCTAssertEqual(session.phase?.name, "Squats")
        session.finishExercise()
        XCTAssertTrue(session.running)
        XCTAssertEqual(session.snapshot.index, 1)
        XCTAssertEqual(session.completedExercises.first?.sets.map(\.reps), [8])
        session.end()
    }
}

final class ChangeExerciseTests: XCTestCase {
    func testReplaceBeforeStartAndRenameOnSummary() async {
        let items = ["Bench", "Incline"].map { PlannedExercise(exercise: Exercise(name: $0, weight: 20, sets: 1, reps: 8, rest: 60, group: .chest)) }
        await MainActor.run {
            let session = GymSession(title: "B", items: items, gym: .regular, getReady: 5,
                                     cue: .off, countdownSeconds: 3, haptics: false, awake: false)
            session.start()
            session.replaceExercise(at: 1, with: Exercise(name: "Cable fly", weight: 10, sets: 1, reps: 12, group: .chest))
            XCTAssertEqual(session.name(1), "Cable fly")
            XCTAssertEqual(session.logs[1].name, "Cable fly")
            XCTAssertTrue(session.namesInSession.contains("cable fly"))
            session.chooseNext(0)
            XCTAssertEqual(session.step, .lift(item: 0, set: 1))
            session.finishSet()
            XCTAssertEqual(session.step, .chooseNext(after: 0))
            session.chooseNext(1)
            session.finishSet()
            XCTAssertEqual(session.step, .done)
            session.renameLog(0, to: Exercise(name: "Chest press machine", weight: 50))
            XCTAssertEqual(session.log?.exercises.first?.name, "Chest press machine")
            session.end()
        }
    }
}

final class LockScreenTests: XCTestCase {
    func testTimeAndNotice() {
        let phase = LockPhase(id: "0", title: "Work", detail: "Next · Rest",
                              duration: 90, elapsed: 3.2, running: true)
        XCTAssertEqual(phase.remaining, 87)
        XCTAssertTrue(phase.notice(at: Date()).contains("01:27"))
        let lift = LockPhase(id: "1", title: "Row", detail: "Set 1",
                             duration: 0, elapsed: 15, running: true)
        XCTAssertEqual(lift.notice(at: Date()), "Set 1")
    }

    func testStaleNextDoesNotSkipTwoIntervals() async {
        let session = await MainActor.run {
            WorkoutSession(workout: Workout(loop: [TimerBlock(.work, 30), TimerBlock(.rest, 10)], rounds: 3),
                           cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        }
        await session.start()
        await MainActor.run {
            defer { session.end() }
            session.advanceLocked(0)
            session.advanceLocked(0)
            XCTAssertEqual(session.snapshot.index, 1)
            session.pause()
            session.advanceLocked(1)
            XCTAssertEqual(session.snapshot.index, 1)
        }
    }

    func testRestNotificationCannotFinishTheNextSet() async {
        await MainActor.run {
            let item = PlannedExercise(exercise: Exercise(name: "Row",weight: 20,sets: 2,reps: 8,rest: 60))
            let session = GymSession(title: "Test",items: [item],gym: .regular,getReady: 5,
                                     cue: .off,countdownSeconds: 3,haptics: false,awake: false)
            session.start()
            defer { session.end() }
            session.advanceLocked(.lift(item: 0,set: 1))
            let rest = GymSession.Step.rest(item: 0,set: 1)
            XCTAssertEqual(session.step,rest)
            session.extendRest(by: 30)
            XCTAssertEqual(session.stepDuration,90)
            session.advanceLocked(rest)
            session.advanceLocked(.getReady(item: 0,set: 2))
            session.advanceLocked(rest)
            XCTAssertEqual(session.step,.lift(item: 0,set: 2))
            XCTAssertEqual(session.doneSets,1)
        }
    }
}

final class CustomLibraryTests: XCTestCase {
    func testCustomExerciseSurvivesReplacementRemovalAndRelaunch() async throws {
        let suite = "library.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let draft = Exercise(name: "  My  row ", weight: 12.5, sets: 4, reps: 11,
                                 rest: 75, increment: 1.25, group: .back)
            let custom = try XCTUnwrap(store.createCustomExercise(draft))
            XCTAssertEqual(custom.name, "My row")
            XCTAssertFalse(store.customNameAvailable(" MY row "))
            XCTAssertFalse(store.customNameAvailable("  LEG extension "))
            XCTAssertNil(store.createCustomExercise(Exercise(name: "  ",weight: 1)))
            let plan = store.routines[0].exercises.map { PlannedExercise(exercise: $0) }
            let session = GymSession(title: "Test", items: plan, gym: .regular, getReady: 5,
                                     cue: .off, countdownSeconds: 3, haptics: false, awake: false)
            session.start()
            defer { session.end() }
            session.replaceExercise(at: 0, with: store.freshExercise(custom))
            XCTAssertEqual(session.name(0), "My row")
            XCTAssertNotEqual(session.items[0].exercise.id,custom.id)
            session.replaceExercise(at: 0, with: plan[0].exercise)
            let copy = try XCTUnwrap(store.addFromLibrary(custom,to: store.routines[0].id))
            XCTAssertNotEqual(copy.id,custom.id)
            store.setWeight(17.5,for: copy.id,alternative: false)
            store.routines[0].exercises.removeAll { $0.id == copy.id }
            let reloaded = WorkoutStore(defaults: defaults, storageFolder: folder)
            let hits = ExerciseLibrary.search("my row",excluding: [],custom: reloaded.customExercises)
            XCTAssertEqual(hits.count,1)
            let saved = try XCTUnwrap(hits.first)
            XCTAssertEqual(saved.id,custom.id)
            XCTAssertEqual(saved.weight,17.5)
            XCTAssertEqual(saved.group,.back)
            XCTAssertEqual(saved.sets,4)
            XCTAssertEqual(saved.reps,11)
            XCTAssertEqual(saved.rest,75)
            XCTAssertEqual(saved.increment,1.25)
            XCTAssertTrue(ExerciseLibrary.search("my row", excluding: ["My row"], custom: hits).isEmpty)
        }
    }

    func testLegacyCustomExerciseWithoutGroup() async throws {
        let suite = "import.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            UserDefaults.standard.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let original = Exercise(name: "My own move", weight: 9, reps: 12)
            store.routines[0].exercises += [original, Exercise(name: "Artis Chest Press",weight: 23)]
            defaults.removeObject(forKey: "customExercises.v312")
            let upgraded = WorkoutStore(defaults: defaults, storageFolder: folder)
            XCTAssertEqual(upgraded.customExercises.map(\.name),["My own move"])
            XCTAssertEqual(upgraded.exercise(original.id)?.reps,12)
            XCTAssertNotNil(upgraded.routines[0].exercises.first { $0.name == "Artis Chest Press" })
            XCTAssertTrue(defaults.bool(forKey: "customExercises.v312"))
        }
    }
}
