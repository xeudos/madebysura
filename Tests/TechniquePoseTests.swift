import XCTest
@testable import Interval

final class TechniquePoseTests: XCTestCase {
    func testEveryMovementChangesAndFitsAllViews() {
        for motion in ExerciseTechnique.Motion.allCases {
            guard let clip = TechniquePose.clips[motion.rawValue] else {
                XCTFail("No frames for \(motion)")
                continue
            }
            XCTAssertEqual(clip.frames.count,17)
            XCTAssertTrue(zip(clip.frames[0],clip.frames[16]).contains { a,b in
                a.a != b.a || a.b != b.b
            }, "\(motion)")
            for angle in 0..<4 {
                for step in 0...8 {
                    let pose = TechniquePose(motion,progress: Double(step)/8,angle: angle)
                    XCTAssertFalse(pose.lines.isEmpty)
                    XCTAssertTrue(pose.lines.allSatisfy { bone in
                        pose.bounds.contains(CGPoint(x: bone.a.x, y: bone.a.y)) &&
                        pose.bounds.contains(CGPoint(x: bone.b.x, y: bone.b.y))
                    }, "\(motion)")
                }
            }
        }
        XCTAssertNotNil(TechniquePose.clips["deadBugOther"])
    }

    func testBarStaysOverChestAndGripRemainsFixed() throws {
        for motion in [ExerciseTechnique.Motion.bench, .incline] {
            let clip = try XCTUnwrap(TechniquePose.clips[motion.rawValue])
            var height = 0.0
            for frame in clip.frames {
                let bar = try XCTUnwrap(frame.first { $0.width == 4 && $0.material == 3 })
                let shoulder = try XCTUnwrap(frame.first { $0.width == 16 && $0.material == 0 })
                XCTAssertEqual(bar.a.z,bar.b.z)
                XCTAssertGreaterThan(bar.a.z,height)
                height = bar.a.z
                XCTAssertTrue((-0.01...17.01).contains(bar.a.x-shoulder.a.x))
                let hands = frame.filter { $0.width == 10 && $0.material == 6 }
                XCTAssertEqual(hands.count,2)
                for hand in hands {
                    XCTAssertEqual(abs(hand.a.y),18)
                    XCTAssertEqual(hand.a.x,bar.a.x)
                    XCTAssertEqual(hand.a.z,bar.a.z)
                }
            }
        }
    }

    func testIsometricAxes() {
        for angle in 0..<4 {
            for axis: SIMD3<Double> in [[1,0,0],[0,1,0],[0,0,1]] {
                let p = TechniquePose.project(axis,angle)
                XCTAssertEqual(hypot(p.x,p.y),1,accuracy: 0.00001)
            }
        }
    }
}
