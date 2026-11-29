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
            let first = WorkoutStore(defaults: preferences, storageFolder: directory)
            XCTAssertEqual(first.appearance, .dark)
            first.appearance = .light
            first.draft.name = "Five-second favorite"
            first.countdownSeconds = 5
            first.savePreset()
            let second = WorkoutStore(defaults: preferences, storageFolder: directory)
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
            XCTAssertTrue(store.presets.contains { $0.name == "Run session 2" })
            store.draft = original
            store.draft.work = 42
            store.updateFavorite()
            XCTAssertEqual(store.presets[0].id, original.id)
            XCTAssertEqual(store.presets[0].work, 42)
            store.duplicateFavorite(store.presets[0])
            XCTAssertNotEqual(store.presets.last?.id, original.id)
            XCTAssertEqual(store.presets.last?.work, 42)
        }
    }
}

final class InstantSkipTests: XCTestCase {
    func testSkipMovesOnImmediately() async throws {
        let session = await MainActor.run {
            WorkoutSession(workout: Workout(getReady: 0, work: 30, rest: 10, rounds: 3),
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
    func testWeightChangesPersistPerGym() async throws {
        let suite = "gym.\(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { UserDefaults.standard.removePersistentDomain(forName: suite); try? FileManager.default.removeItem(at: folder) }
        try await MainActor.run {
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let store = WorkoutStore(defaults: defaults, storageFolder: folder)
            let legs = try XCTUnwrap(store.routines.first)
            let extensionID = try XCTUnwrap(legs.exercises.first { $0.name == "Leg extension" }?.id)
            store.setWeight(67.5, for: extensionID, alternative: false)
            store.gym = .lijnbaan
            store.setWeight(57.5, for: extensionID, alternative: false)
            let reopened = WorkoutStore(defaults: defaults, storageFolder: folder)
            let saved = try XCTUnwrap(reopened.exercise(extensionID))
            XCTAssertEqual(saved.weight, 67.5)
            XCTAssertEqual(saved.lbWeight, 57.5)
            XCTAssertEqual(reopened.gym, .lijnbaan)
        }
    }
}

final class GymSessionTests: XCTestCase {
    func testSetRestGetReadyFlowAndLog() async throws {
        let items = [PlannedExercise(exercise: Exercise(name: "Leg press", weight: 100, sets: 2, reps: 10, rest: 60)),
                     PlannedExercise(exercise: Exercise(name: "Glute bridge", weight: 10, kind: .added, sets: 1, reps: 10, rest: 60))]
        await MainActor.run {
            let session = GymSession(title: "A", items: items, gym: .regular, getReady: 10, transition: 120,
                                     cue: .off, countdownSeconds: 3, haptics: false, awake: false)
            session.start()
            XCTAssertEqual(session.step, .getReady(item: 0, set: 1))
            session.skip()
            XCTAssertEqual(session.step, .lift(item: 0, set: 1))
            session.changeWeight(0, by: 2.5)
            session.finishSet()
            XCTAssertEqual(session.step, .rest(item: 0, set: 1))
            XCTAssertEqual(session.stepDuration, 60)
            session.setReps(12, item: 0, set: 1)
            session.skip()
            XCTAssertEqual(session.step, .getReady(item: 0, set: 2))
            session.skip()
            session.finishSet()
            XCTAssertEqual(session.step, .rest(item: 0, set: 2))
            XCTAssertEqual(session.stepDuration, 120, "Switching exercise uses the longer rest")
            session.skip(); session.skip()
            XCTAssertEqual(session.step, .lift(item: 1, set: 1))
            session.finishSet()
            XCTAssertEqual(session.step, .done)
            let log = session.log
            XCTAssertEqual(log?.exercises.count, 2)
            XCTAssertEqual(log?.exercises.first?.sets.map(\.weight), [102.5, 102.5])
            XCTAssertEqual(log?.exercises.first?.sets.map(\.reps), [12, 10])
            session.end()
        }
    }
}
