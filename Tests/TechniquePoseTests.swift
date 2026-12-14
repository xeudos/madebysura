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
