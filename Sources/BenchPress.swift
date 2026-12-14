import Foundation

// Local axes run toward the feet, across the bench and vertically up.
// Project only after positioning the hands, so the two ends of the bar stay level.
struct BenchPress {
    typealias Segment = TechniquePose.Segment
    let segments: [Segment]
    let head: Joint
    let reach: Double
    let height: Double
    let halfGrip: Double
    static let halfShoulders = 19.0

    init(_ motion: ExerciseTechnique.Motion, progress t: Double) {
        let incline = motion != .bench
        let separate = motion == .inclineDumbbells
        let pitch = incline ? Double.pi / 6 : 0
        let run = 52 * cos(pitch), rise = 52 * sin(pitch)
        func project(_ x: Double, _ y: Double, _ z: Double) -> Joint {
            Joint(142 + 0.72*(x-run) + 0.694*y, 121 + 0.468*(x-run) - 0.45*y - 0.76*(z+rise))
        }
        var result: [Segment] = []
        func draw(_ a: Joint, _ b: Joint, _ width: Double, _ style: TechniquePose.Style) {
            result.append(Segment(start: a, end: b, width: width, style: style))
        }
        for x in [-12.0,run+9] {
            let base = project(x,0,-rise-49)
            draw(project(x,0,-rise-13),base,6,.equipment)
            draw(project(x,-14,-rise-49),project(x,14,-rise-49),5,.equipment)
        }
        draw(project(-29,0,29*sin(pitch)-13),project(run,0,-rise-13),23,.equipment)
        draw(project(run,0,-rise-13),project(run+20,0,-rise-13),21,.equipment)
        for side in [1.0,-1.0] {
            let knee = project(run+32,side*23,-rise+2)
            let ankle = project(run+31,side*25,-rise-43)
            draw(project(run,side*7,-rise),knee,13,.body)
            draw(knee,ankle,10,.body)
            draw(ankle,project(run+45,side*30,-rise-45),8,.body)
        }
        head = project(-23*cos(pitch),0,23*sin(pitch)+2)
        draw(project(0,0,0),head,11,.body)
        draw(project(0,0,0),project(run,0,-rise),26,.body)
        let shoulders = Self.halfShoulders
        draw(project(0,-shoulders,0),project(0,shoulders,0),15,.body)

        let x = (incline ? 13.0 : 17.0) * (1-t) * (1-t)
        let z = 15 + 43*t
        let grip = shoulders + (separate ? 13*(1-t) : 0)
        reach = x
        height = z
        halfGrip = grip

        // Two equal links meeting in the plane defined by the wrist and an
        // outward elbow guide. Remove its component along the arm first.
        let dy = grip - shoulders
        let lengthSquared = x*x + dy*dy + z*z
        let dot = (1.35*x + dy) / lengthSquared
        let u = 1.35 - dot*x, v = 1 - dot*dy, w = -dot*z
        let scale = sqrt(max(0, 29*29 - lengthSquared/4) / (u*u + v*v + w*w))
        for side in [1.0,-1.0] {
            let elbow = project(x/2 + scale*u,side*(shoulders + dy/2 + scale*v),z/2 + scale*w)
            draw(project(0,side*shoulders,0),elbow,10,.active)
            draw(elbow,project(x,side*grip,z),8,.active)
        }
        func bar(_ lateral: Double, _ up: Double = 0) -> Joint { project(x,lateral,z+up) }
        if !separate { draw(bar(-80),bar(80),5,.steel) }
        for side in [1.0,-1.0] {
            let hand = side*grip
            if separate { draw(bar(hand-14),bar(hand+14),4,.steel) }
            let plates = separate ? [hand-11,hand+11] : [side*67]
            let radius = separate ? 7.0 : 17.0
            for y in plates {
                draw(bar(y,-radius),bar(y,radius),separate ? 6 : 10,.plate)
            }
            draw(bar(hand-1),bar(hand+1),10,.grip)
        }
        segments = result
    }
}
