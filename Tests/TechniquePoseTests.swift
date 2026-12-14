import XCTest
@testable import Interval

final class TechniquePoseTests: XCTestCase {
    func testEveryMovementChangesAndFits() {
        for motion in ExerciseTechnique.Motion.allCases {
            let start = TechniquePose(motion, progress: 0)
            let end = TechniquePose(motion, progress: 1)
            XCTAssertTrue(zip(start.lines, end.lines).contains { a, b in
                a.end.x != b.end.x || a.end.y != b.end.y
            }, "\(motion)")
            for step in 0...20 {
                let pose = TechniquePose(motion, progress: Double(step)/20)
                for joint in pose.lines.flatMap({ [$0.start, $0.end] }) + [pose.head] {
                    XCTAssertTrue((0...240).contains(joint.x) && (-20...200).contains(joint.y), "\(motion) \(joint)")
                }
            }
        }
    }
}

extension TechniquePoseTests {
    func testBarStaysOverChestAndGripRemainsFixed() {
        for motion in [ExerciseTechnique.Motion.bench, .incline] {
            var previous = BenchPress(motion, progress: 0)
            for i in 1...40 {
                let frame = BenchPress(motion, progress: Double(i)/40)
                XCTAssertEqual(frame.halfGrip, BenchPress.halfShoulders)
                XCTAssertLessThan(frame.reach, previous.reach)
                XCTAssertLessThan(frame.reach, 18)
                XCTAssertGreaterThan(frame.height, previous.height)
                XCTAssertEqual(frame.segments.filter { $0.style == .grip }.count, 2)
                XCTAssertEqual(frame.segments.filter { $0.style == .steel }.count, 1)
                previous = frame
            }
            XCTAssertEqual(previous.reach, 0)
        }
    }

    func testDumbbellsAreIndependent() {
        let pose = TechniquePose(.inclineDumbbells, progress: 0.5)
        XCTAssertEqual(pose.lines.filter { $0.style == .steel }.count, 2)
        XCTAssertEqual(pose.lines.filter { $0.style == .plate }.count, 4)
    }
}
