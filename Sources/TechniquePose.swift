import Foundation

// Every joint uses the same three world axes. Rotating changes the camera only.
struct TechniquePose {
    typealias Point = SIMD3<Double>
    struct Bone {
        let a, b: Point
        let width: Double
        let material: Int
    }
    struct Clip {
        let frames: [[Bone]]
        let bounds: [CGRect]

        init(_ frames: [[Bone]]) {
            self.frames = frames
            // Stable framing for the full repetition, even as the athlete moves.
            bounds = (0..<4).map { angle in
                var box = CGRect.null
                for frame in frames {
                    for bone in frame {
                        for p in [bone.a, bone.b] {
                            let q = TechniquePose.project(p, angle)
                            let r = bone.width / 2
                            box = box.union(CGRect(x: q.x-r, y: q.y-r, width: bone.width, height: bone.width))
                        }
                    }
                }
                return box.insetBy(dx: -8, dy: -8)
            }
        }
    }

    static let clips: [String: Clip] = {
        guard let url = Bundle.main.url(forResource: "Poses", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let tracks = try? JSONDecoder().decode([String: [[[Double]]]].self, from: data)
        else { return [:] }
        return tracks.mapValues { frames in
            Clip(frames.map { frame in
                frame.map { r in
                    Bone(a: Point(r[0],r[1],r[2]), b: Point(r[3],r[4],r[5]), width: r[6], material: Int(r[7]))
                }
            })
        }
    }()

    static func project(_ p: Point, _ angle: Int) -> Point {
        let x, y: Double
        switch angle {
        case 1: x = -p.y; y = p.x
        case 2: x = -p.x; y = -p.y
        case 3: x = p.y; y = -p.x
        default: x = p.x; y = p.y
        }
        return Point((x+y)*0.8660254037844386, (x-y)*0.5-p.z, x-y+p.z)
    }

    let lines: [Bone]
    let bounds: CGRect

    init(_ motion: ExerciseTechnique.Motion, progress: Double, alternate: Bool = false, angle: Int = 0) {
        let key = motion == .deadBug && alternate ? "deadBugOther" : motion.rawValue
        guard let clip = Self.clips[key], clip.frames.count >= 2 else {
            lines = []
            bounds = .zero
            return
        }
        let camera = angle & 3
        bounds = clip.bounds[camera]
        let index = min(1,max(0,progress)) * Double(clip.frames.count-1)
        let first = min(clip.frames.count-2,Int(index))
        let fraction = index-Double(first)
        var strokes: [Bone] = []
        strokes.reserveCapacity(160)
        for (start,end) in zip(clip.frames[first],clip.frames[first+1]) {
            let a = Self.project(start.a + (end.a-start.a)*fraction,camera)
            let b = Self.project(start.b + (end.b-start.b)*fraction,camera)
            // Split long pieces for correct occlusion where a bar crosses an arm.
            let delta = start.b-start.a
            let length = sqrt(delta.x*delta.x + delta.y*delta.y + delta.z*delta.z)
            let count = max(1,Int(ceil(length/9)))
            let step = (b-a)/Double(count)
            for i in 0..<count {
                let p = a+step*Double(i)
                strokes.append(Bone(a: p,b: p+step,width: start.width,material: start.material))
            }
        }
        lines = strokes.sorted { $0.a.z + $0.b.z < $1.a.z + $1.b.z }
    }
}
