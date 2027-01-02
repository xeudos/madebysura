import XCTest

final class SessionControlsTests: XCTestCase {
    private func launch(largeText: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--session-ui-test"]
        if largeText { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launchEnvironment["LC_HOME_PATH"] = "/ui-test-host"
        app.launch()
        return app
    }
    private func assertVisible(_ button: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(button.waitForExistence(timeout: 15), file: file, line: line)
        XCTAssertTrue(button.isHittable, file: file, line: line)
        XCTAssertGreaterThanOrEqual(button.frame.minY, app.frame.minY, file: file, line: line)
        XCTAssertLessThanOrEqual(button.frame.maxY, app.frame.maxY, file: file, line: line)
    }
    func testControlsStayVisibleAndSkipIsInstant() {
        let app = launch()
        let skip = app.buttons["session.skip"]
        let primary = app.buttons["session.primary"]
        assertVisible(skip, in: app)
        assertVisible(primary, in: app)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Pinned timer controls"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        skip.tap()
        // No delay any more: the timer keeps running and the next interval (Rest) shows straight away.
        XCTAssertTrue(primary.label.contains("Pause"))
        XCTAssertTrue(app.staticTexts["REST"].waitForExistence(timeout: 2))
        assertVisible(skip, in: app)
    }
    // Exercise the real Run tab, rather than launching SessionScreen directly.
    private func assertRunStarts(stretch: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let app = XCUIApplication()
        app.launch()
        let run = app.tabBars.buttons["Run"]
        XCTAssertTrue(run.waitForExistence(timeout: 10), file: file, line: line)
        run.tap()
        let start = app.buttons["run.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10), file: file, line: line)
        XCTAssertTrue(app.staticTexts["5 × 1.5 min run"].exists, file: file, line: line)
        let stretchToggle = app.switches["run.stretchFirst"]
        XCTAssertTrue(stretchToggle.waitForExistence(timeout: 5), file: file, line: line)
        if !stretchToggle.isHittable { app.swipeUp() }
        if (stretchToggle.value as? String == "1") != stretch { stretchToggle.tap() }
        if !start.isHittable { app.swipeUp() }
        XCTAssertTrue(start.isHittable, file: file, line: line)
        start.tap()
        // Long run audio is rendered before playback starts.
        let primary = app.buttons["session.primary"]
        XCTAssertTrue(primary.waitForExistence(timeout: 45), file: file, line: line)
        XCTAssertTrue(primary.label.contains("Pause"), file: file, line: line)
        if stretch {
            XCTAssertTrue(app.buttons["session.skipStretch"].exists, file: file, line: line)
        } else {
            XCTAssertTrue(app.staticTexts["WARM UP"].exists, file: file, line: line)
        }
        app.terminate()
    }

    func testRunDashboardAndWalkOptions() {
        let app = XCUIApplication()
        app.launch()
        let run = app.tabBars.buttons["Run"]
        XCTAssertTrue(run.waitForExistence(timeout: 12))
        run.tap()
        XCTAssertTrue(app.buttons["run.start"].waitForExistence(timeout: 10))
        let dashboard = XCTAttachment(screenshot: app.screenshot())
        dashboard.name = "Run dashboard"
        dashboard.lifetime = .keepAlways
        add(dashboard)
        XCTAssertFalse(app.buttons["run.step.p1-4"].exists)
        let plan = app.buttons["run.plan"]
        XCTAssertTrue(plan.waitForExistence(timeout: 5))
        plan.tap()
        let bridge = app.buttons["run.step.p1-4"]
        XCTAssertTrue(bridge.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["run.step.p1-3"].exists)
        let phase = XCTAttachment(screenshot: app.screenshot())
        phase.name = "Phase one walking options"
        phase.lifetime = .keepAlways
        add(phase)
    }

    func testStartRunWithStretch() { assertRunStarts(stretch: true) }
    func testStartRunWithoutStretch() { assertRunStarts(stretch: false) }

    func testControlsStayOnScreenWithLargeAccessibilityText() {
        let app = launch(largeText: true)
        assertVisible(app.buttons["session.skip"], in: app)
        assertVisible(app.buttons["session.primary"], in: app)
        app.swipeUp()
        assertVisible(app.buttons["session.skip"], in: app)
        assertVisible(app.buttons["session.primary"], in: app)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Pinned controls with large accessibility text"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}

final class GymDashboardTests: XCTestCase {
    func testBoulderingFromGym() {
        let app = XCUIApplication()
        app.launch()
        let climb = app.buttons["Log bouldering"]
        XCTAssertTrue(climb.waitForExistence(timeout: 15))
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Gym weekly dashboard"
        shot.lifetime = .keepAlways
        add(shot)
        climb.tap()
        let save = app.buttons["Save session"]
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        if !save.isHittable { app.swipeUp() }
        save.tap()
        XCTAssertTrue(app.staticTexts["Bouldering logged"].waitForExistence(timeout: 8))
        app.buttons["Done"].tap()
        XCTAssertTrue(climb.waitForExistence(timeout: 8))
        let updated = XCTAttachment(screenshot: app.screenshot())
        updated.name = "Gym after activity"
        updated.lifetime = .keepAlways
        add(updated)
        app.tabBars.buttons["Log"].tap()
        XCTAssertTrue(app.staticTexts["Bouldering"].waitForExistence(timeout: 10))
        let history = XCTAttachment(screenshot: app.screenshot())
        history.name = "History after activity"
        history.lifetime = .keepAlways
        add(history)
    }
}

final class AppearanceTests: XCTestCase {
    func testMainTabsInBothAppearances() {
        for scheme in ["light", "dark"] {
            let app = XCUIApplication()
            app.launchArguments = ["--preview-" + scheme]
            app.launch()
            for tab in ["Gym", "Run", "Timer", "Log", "Settings"] {
                let button = app.tabBars.buttons[tab]
                XCTAssertTrue(button.waitForExistence(timeout: 12))
                button.tap()
                XCTAssertTrue(app.navigationBars[tab].waitForExistence(timeout: 8))
                let shot = XCTAttachment(screenshot: app.screenshot())
                shot.name = scheme + "-" + tab
                shot.lifetime = .keepAlways
                add(shot)
            }
            app.terminate()
        }
    }
}

final class ExerciseMenuTests: XCTestCase {
    func testTopAddButtonAndSwipeToRemoveFromRoutine() {
        let app = XCUIApplication()
        app.launch()
        let legs = app.staticTexts["A · Legs"]
        XCTAssertTrue(legs.waitForExistence(timeout: 12))
        legs.tap()

        let add = app.buttons["gym.addExercise"]
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.tap()

        let exercise = app.staticTexts["Leg extension"].firstMatch
        XCTAssertTrue(exercise.waitForExistence(timeout: 8))
        exercise.swipeRight()
        let remove = app.buttons["exercise.remove.Leg extension"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        remove.tap()
        let libraryExercise = app.buttons["Leg extension"].firstMatch
        XCTAssertTrue(libraryExercise.waitForExistence(timeout: 8))
        libraryExercise.press(forDuration: 0.8)
        let technique = app.buttons["Technique"].firstMatch
        XCTAssertTrue(technique.waitForExistence(timeout: 8))
        technique.tap()
        XCTAssertTrue(app.navigationBars["Technique"].waitForExistence(timeout: 8))
    }
}

final class WorkoutExerciseCreationTests: XCTestCase {
    func testCreateFromChangeExercise() {
        let app = XCUIApplication()
        app.launchArguments = ["-stretchFirst.v1", "NO"]
        app.launch()
        let push = app.staticTexts["B · Push"].firstMatch
        XCTAssertTrue(push.waitForExistence(timeout: 12))
        push.tap()
        let start = app.buttons["gym.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        start.tap()
        let first = app.buttons["gym.choose.0"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.press(forDuration: 0.9)
        let change = app.buttons["Change exercise"].firstMatch
        XCTAssertTrue(change.waitForExistence(timeout: 6))
        change.tap()
        let create = app.buttons["exercise.create"].firstMatch
        XCTAssertTrue(create.waitForExistence(timeout: 8))
        create.tap()
        let name = app.textFields["exercise.name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 6))
        name.tap()
        let title = "Custom press " + String(UUID().uuidString.prefix(4))
        name.typeText(title)
        app.buttons["exercise.save"].firstMatch.tap()
        let replacement = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@",title)).firstMatch
        XCTAssertTrue(replacement.waitForExistence(timeout: 8))
    }
}
