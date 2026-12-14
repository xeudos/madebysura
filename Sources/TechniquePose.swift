import Foundation

// Coordinates in a 240 × 200 stage, angles clockwise from the horizontal.
struct Joint {
    let x, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }

    func offset(_ dx: Double, _ dy: Double) -> Self { Joint(x + dx, y + dy) }
    func extend(_ length: Double, _ degrees: Double) -> Self {
        let angle = degrees * .pi / 180
        return offset(length * cos(angle), length * sin(angle))
    }

    // Fix the hand or foot to a support while bending the intervening joint.
    func bend(to end: Joint, length: Double, side: Double) -> Self {
        let dx = end.x - x, dy = end.y - y
        let distance = max(0.001, hypot(dx, dy))
        let scale = side * sqrt(max(0, length * length - distance * distance / 4)) / distance
        return offset(dx / 2 - dy * scale, dy / 2 + dx * scale)
    }
}

struct TechniquePose {
    typealias P = Joint
    enum Style { case equipment, body, active, far, steel, plate, grip }
    struct Segment {
        let start, end: Joint
        let width: Double
        let style: Style
    }
    var lines: [Segment] = []
    let head: Joint


    init(_ motion: ExerciseTechnique.Motion, progress t: Double, alternate: Bool = false) {
        var parts: [Segment] = []
        func line(_ a: P, _ b: P, _ width: Double = 5, _ style: Style = .equipment) {
            parts.append(Segment(start: a, end: b, width: width, style: style))
        }
        func limb(_ a: P, _ b: P, _ c: P, _ style: Style, leg: Bool = false) {
            line(a, b, leg ? 13 : 10, style)
            line(b, c, leg ? 10 : 8, style)
        }
        func seat(_ p: P, back: Bool = true) {
            let base = p.offset(-14, 12)
            line(base, base.offset(48, 0), 8)
            line(p.offset(6, 12), P(p.x + 6, 185))
            if back { line(base, base.offset(0, -55), 8) }
        }
        func dumbbell(_ hand: P) {
            line(hand.offset(-11,0),hand.offset(11,0),4,.steel)
            for x in [-8.0,8.0] { line(hand.offset(x,-4),hand.offset(x,4),5,.plate) }
        }
        if motion == .bench || motion == .incline || motion == .inclineDumbbells {
            let press = BenchPress(motion, progress: t)
            head = press.head
            lines = press.segments
            return
        }
        var hip = P(115, 98), angle = -90.0
        var knee = P(115, 138), ankle = P(115, 178), foot = 0.0
        var facing = false, doubleLeg = false, activeLeg = false, activeCore = false
        var arm = 86.0, forearm = 76.0

        switch motion {
        case .kneeExtension, .seatedCurl, .legPress, .row, .chest, .overhead, .machinePress, .pulldown,
             .rearFly, .spread, .squeeze, .inversion, .crunch, .preacher, .armExtension,
             .sittingCurl, .inclineCurl:
            hip = P(92, 136)
            facing = [.overhead, .machinePress, .pulldown, .rearFly, .spread, .squeeze, .inversion].contains(motion)
            if facing { hip = P(120, 136) }
            doubleLeg = facing
            knee = hip.offset(40, 0)
            ankle = knee.offset(0, 42)
            if motion == .inclineCurl {
                angle = -110
                line(hip.offset(-6, 5), hip.offset(-6, 5).extend(58, angle), 8)
            }
            seat(hip, back: ![.row, .rearFly, .inclineCurl, .sittingCurl, .preacher].contains(motion))
            if motion == .kneeExtension || motion == .seatedCurl {
                let rotation = motion == .kneeExtension ? 90 - 87*t : 5 + 105*t
                ankle = knee.extend(40, rotation)
                foot = rotation - 90
                activeLeg = true
                let pad = knee.extend(34, rotation).extend(9, rotation + (motion == .kneeExtension ? -90 : 90))
                line(knee, pad, 4)
                line(pad, pad.offset(0, 1), 12)
            } else if motion == .legPress {
                ankle = P(146 + 21*t, 110)
                knee = hip.bend(to: ankle, length: 40, side: -1)
                foot = -90
                line(ankle.offset(5,-23), ankle.offset(5,9), 7)
                activeLeg = true
            } else if motion == .row {
                ankle = P(168, 160)
                knee = hip.bend(to: ankle, length: 40, side: -1)
            } else if motion == .crunch {
                angle += 46*t
                activeCore = true
            } else if motion == .sittingCurl { angle += 20 }
        case .proneCurl, .inclinedRow, .tBar:
            hip = P(116, 128)
            angle = motion == .proneCurl ? 180 : -140
            knee = hip.extend(40, motion == .proneCurl ? 0 : 35)
            ankle = knee.extend(40, motion == .proneCurl ? -112*t : 42)
            foot = motion == .proneCurl ? 85 - 112*t : 0
            activeLeg = motion == .proneCurl
            line(hip.offset(0, 13), hip.offset(0, 13).extend(62, angle), 9)
            line(hip.offset(-20, 10), P(96,185))
            if activeLeg { line(hip.offset(0,13), knee.offset(0,13), 9) }
        case .squat, .singleSquat, .hinge, .cableHinge, .calf, .kickback:
            activeLeg = true
            if motion == .calf || motion == .kickback || motion == .singleSquat {
                if motion == .calf {
                    foot = 48*t
                    ankle = P(132,182).extend(17, 180+foot)
                    hip = ankle.offset(0,-80)
                } else if motion == .kickback {
                    angle = -71
                    knee = hip.extend(40, 90+34*t)
                    ankle = knee.extend(40, 95+34*t)
                    limb(hip, P(115,138), P(115,178), .far, leg: true)
                    line(P(115,182), P(131,182), 7, .far)
                }
                line(P(169, 77), P(169, 185))
            }
            if motion == .squat || motion == .singleSquat || motion == .hinge || motion == .cableHinge {
                let hinge = motion == .hinge || motion == .cableHinge
                knee = ankle.extend(40, -90 + (hinge ? 6 : 25)*t)
                hip = knee.extend(40, -90 - (hinge ? 32 : 85)*t)
                angle += (hinge ? 68 : 34)*t
                if motion == .singleSquat {
                    let free = hip.extend(39, 85-91*t)
                    limb(hip, free, free.extend(40, 90-83*t), .far, leg: true)
                }
            } else if motion == .calf {
                knee = hip.offset(0,40)
                let free = hip.offset(9,37)
                limb(hip, free, free.offset(-31,20), .far, leg: true)
            }
        case .skull:
            hip = P(129, 136)
            angle = 180
            knee = hip.offset(40,0)
            ankle = knee.offset(0,42)
            line(hip.offset(0,13), hip.offset(0,13).extend(82,angle), 8)
            line(hip.offset(0,13), knee.offset(0,13), 8)
            line(hip.offset(0,13), P(129,185))
        case .bridge, .thrust, .floorCrunch, .reverseCrunch, .deadBug:
            let raised = motion == .thrust
            activeCore = true
            let shoulder = P(63, raised ? 137 : 173)
            let lift = raised ? -35 + 35*t : 22*t
            hip = shoulder.extend(52, -lift)
            angle = 180-lift
            if raised { line(P(35,150), P(75,150), 10); line(P(54,150), P(54,185)) }
            ankle = P(168,178)
            knee = hip.bend(to: ankle, length: 40, side: -1)
            if motion == .floorCrunch { angle = 180+35*t }
            if motion == .reverseCrunch || motion == .deadBug {
                if motion == .reverseCrunch {
                    angle = 180-20*t
                    hip = shoulder.extend(52, -20*t)
                }
                knee = hip.extend(40, -90-35*t)
                ankle = knee.extend(40,-35*t)
                foot = -90-35*t
            }
        case .pushUp:
            ankle = P(46,170)
            foot = 95
            angle = -26 + 21*t
            knee = ankle.extend(40,angle)
            hip = knee.extend(40,angle)
        case .pullUp, .dip:
            hip = P(120, motion == .pullUp ? 127-34*t : 113-32*t)
            if motion == .pullUp {
                facing = true
                doubleLeg = true
                line(P(63,17), P(177,17), 6)
            } else {
                knee = hip.offset(0,39)
                ankle = knee.offset(-37,12)
                line(P(108,96), P(143,96), 7)
                line(P(143,96), P(143,185))
            }
        case .twist:
            hip = P(120,156)
            facing = true
            doubleLeg = true
            activeCore = true
        case .kneelingCrunch:
            knee = P(121,177)
            ankle = P(81,177)
            hip = knee.offset(-10,-39)
            angle += 62*t
            activeCore = true
        case .fly, .lateral, .cableRaise, .delts, .shrug, .facePull:
            facing = true
            doubleLeg = true
            hip = P(120,98)
        default: break
        }
        let shoulder = hip.extend(52,angle).offset(motion == .twist ? 10*(2*t-1) : 0,0)
        let neck = shoulder.extend(10,angle)
        head = neck.extend(11,angle)

        if motion == .deadBug {
            let still = hip.offset(0,-40)
            let moving = hip.extend(40,-90+78*t)
            limb(hip, still, still.offset(40,0), alternate ? .active : .far, leg: true)
            limb(hip, moving, moving.extend(40,-7*t), alternate ? .far : .active, leg: true)
        } else if doubleLeg {
            for sign in [-1.0,1.0] {
                let seated = hip.y == 136
                let open = motion == .spread || motion == .squeeze
                let gap = open ? 11+31*(motion == .spread ? t : 1-t) : 18
                let k = hip.offset(sign*gap, motion == .twist ? -12 : (seated ? 6 : 39))
                let a = P(k.x, seated ? 178 : k.y + (motion == .pullUp ? 12 : 40))
                let inversion = motion == .inversion && sign > 0
                let style: Style = open || inversion ? .active : .body
                limb(hip.offset(7*sign,0), k, a, style, leg:true)
                let toe = inversion ? a.offset(5-18*t,6-4*t) : a.offset(sign*9,4)
                line(a,toe,8,style)
                if inversion { line(toe,P(204,179),2) }
            }
        } else {
            let style: Style = activeLeg ? .active : .body
            limb(hip,knee,ankle,style,leg:true)
            line(ankle,ankle.extend(17,foot),8,style)
        }

        let torso: Style = activeCore ? .active : .body
        line(shoulder,neck,10,torso)
        line(hip,shoulder, facing ? 27 : 21,torso)
        if facing { line(shoulder.offset(-14,0),shoulder.offset(14,0),16,torso) }
        let armStyle: Style = activeCore || activeLeg || [.spread,.squeeze,.inversion].contains(motion) ? .far : .active
        if facing {
            let amount = motion == .twist ? 2*t-1 : 0
            for sign in [-1.0,1.0] {
                let s = shoulder.offset((16-7*abs(amount))*sign, motion == .shrug ? -10*t : 0)
                func relative(_ x: Double, _ y: Double) -> P { s.offset(x*sign,y) }
                var e = relative(6,27), h = relative(7,53)
                switch motion {
                case .overhead, .machinePress:
                    e = relative(25-18*t, 3-29*t)
                    h = e.offset(-sign*4*t,-26)
                    if motion == .machinePress {
                        line(relative(53,-46),h,4)
                        line(h.offset(-8,0),h.offset(8,0),5,.steel)
                    }
                case .pullUp, .pulldown:
                    let y = motion == .pullUp ? 17 : 30+58*t
                    h = P(120+sign*37,y)
                    e = s.bend(to:h,length:29,side:sign)
                    if sign > 0 && motion == .pulldown { line(P(68,y),P(172,y),6);line(P(120,8),P(120,y),2) }
                case .lateral, .cableRaise, .delts:
                    let a = 81-81*t
                    e = s.extend(28,sign > 0 ? a : 180-a)
                    h = e.extend(27,sign > 0 ? a+6 : 174-a)
                case .fly, .rearFly, .facePull:
                    let spread = motion == .fly ? 1-t : t
                    e = relative(4+24*spread,11-9*spread)
                    h = relative(-12+65*spread,6-6*spread)
                    if motion == .facePull { h = relative(-12+23*t, 6-25*t) }
                case .twist:
                    e = relative(8,21).offset(22*amount,0)
                    h = shoulder.offset(39*amount+sign*3,31)
                default: break
                }
                if motion == .delts {
                    h = e.offset(0,-21)
                    line(e,e.offset(0,5),12,.equipment)
                }
                if motion == .cableRaise { line(h, P(120-sign*39,182),2) }
                limb(s,e,h,armStyle)
                if [.lateral,.shrug,.overhead].contains(motion) { dumbbell(h) }
            }
        } else {
            var target: P?
            switch motion {
            case .chest, .pallof, .row:
                let reach = motion == .row ? 1-t : t
                target = shoulder.offset(12+43*reach, motion == .row ? 24 : 9)
                if motion == .row, let target { line(target,P(213,134),2) }
            case .inclinedRow, .tBar: target = shoulder.offset(5 + 15*t,54 - 39*t)
            case .curl, .inclineCurl, .sittingCurl, .cableCurl, .awayCurl: arm = 86; forearm = 81-142*t
            case .pushdown: arm = 86; forearm = -12+96*t
            case .armExtension, .preacher:
                arm = 43
                forearm = motion == .preacher ? 43-106*t : -63+106*t
                line(shoulder.offset(0,10),shoulder.offset(30,40),8)
            case .triceps: arm = -108; forearm = -232+124*t
            case .skull: arm = -90; forearm = -200+110*t
            case .sweep: arm = 6+69*t; forearm = arm+8
            case .dip: target = P(120,96)
            case .pushUp: target = P(175,181)
            case .squat: arm = 25; forearm = -80
            case .singleSquat, .calf, .kickback: target = P(169,82)
            case .hinge: arm = 83+10*t; forearm = arm
            case .cableHinge: target = hip.offset(12-24*t,28)
            case .proneCurl: arm = 130; forearm = -72
            case .bridge, .thrust, .reverseCrunch: arm = 6; forearm = 0
            case .floorCrunch, .crunch, .kneelingCrunch: arm = angle+113; forearm = angle+9
            case .deadBug:
                limb(shoulder,shoulder.offset(0,-27),shoulder.offset(0,-54),alternate ? .far : .active)
                arm = -90-84*t
                forearm = arm
            default: arm = 77; forearm = 14
            }
            let elbow = target.map { shoulder.bend(to:$0,length:29,side:(motion == .inclinedRow || motion == .tBar) ? -1 : 1) } ?? shoulder.extend(28,arm)
            let hand = target ?? elbow.extend(28,forearm)
            switch motion {
            case .tBar: line(hand,P(167,182),5,.steel)
            case .cableCurl: line(hand,P(198,182),2)
            case .cableHinge,.awayCurl: line(hand,P(34,182),2)
            case .pushdown,.sweep: line(hand,P(191,12),2)
            case .chest: line(hand,hand.offset(0,12),5,.steel)
            default: break
            }
            limb(shoulder,elbow,hand,motion == .deadBug && alternate ? .active : armStyle)
            if [.hinge,.curl,.inclineCurl,.sittingCurl,.skull,.triceps,.inclinedRow].contains(motion) {
                dumbbell(hand)
            }
        }
        lines = parts
    }
}
