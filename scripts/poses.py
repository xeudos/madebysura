"""Bake articulated poses in centimetres. X forward, Y across, Z up.
Only the keyframes ship. iOS interpolates and projects them at display time.
"""
import json
import re
import sys
from math import cos, sin, radians, sqrt
from pathlib import Path


class V(tuple):
    def __new__(cls, x=0, y=0, z=0):
        return tuple.__new__(cls, (x, y, z))

    def __add__(a, b):
        return V(*(x+y for x, y in zip(a, b)))

    def __sub__(a, b):
        return V(*(x-y for x, y in zip(a, b)))

    def __mul__(a, n):
        return V(*(x*n for x in a))

    def dot(a, b):
        return sum(x*y for x, y in zip(a, b))

    def unit(a):
        return a * (1/sqrt(max(1e-8, a.dot(a))))


X, Y, Z = V(1), V(0, 1), V(0, 0, 1)


def arc(angle, axis=X):
    return axis*cos(radians(angle)) + Z*sin(radians(angle))


def yaw(angle):
    return X*cos(radians(angle)) + Y*sin(radians(angle))


def bend(a, b, pole, length=30):
    """Two equal bones, bend toward the projected pole."""
    d = b-a
    u = d.unit()
    return a + d*.5 + (pole-u*pole.dot(u)).unit()*sqrt(max(0, length**2-d.dot(d)/4))


BODY, MOVE, PAD, METAL, WEIGHT, CABLE, SKIN, SHOE = range(8)


def pose(m, t, alternate=False):
    lines = []

    def line(a, b, width=5, color=PAD):
        lines.append([*a, *b, width, color])

    def bench(a, b):
        line(a, b, 21)
        for p in (a, b):
            base = V(p[0], 0, 3)
            line(p, base, 6)
            line(base-Y*17, base+Y*17, 5)

    def bar(c, axis=Y, span=72, size=27):
        line(c-axis*span, c+axis*span, 4, METAL)
        for sign in (-1, 1):
            p = c+axis*((span-6)*sign)
            line(p-axis*2, p+axis*2, size, WEIGHT)
            line(p+axis*3, p+axis*6, 6, METAL)

    def cable(a, b):
        line(a, b, 1.8, CABLE)
        line(b, b, 6, METAL)

    leg = m in 'standingCurl standingCalf seatedCalf calfPress hipOut hipIn hipBack hipFront gluteDrive machineLift legPress kneeExtension seatedCurl proneCurl squat singleSquat hack smith hinge cableHinge spread squeeze kickback calf inversion'.split()
    core = m in 'lumbar backBench rotary totalAbs twist floorCrunch crunch reverseCrunch kneelingCrunch bridge thrust deadBug'.split()
    seated = m in 'seatedCalf calfPress inclineMachine reverseMachine pullOver traction lumbar seatedDip totalAbs rotary legPress kneeExtension seatedCurl spread squeeze inversion chest fly overhead neutral arnold machinePress delts rearFly pulldown row lowRow highRow singleRow inclineCurl sittingCurl preacher armExtension crunch'.split()
    press = m in ('decline','bench', 'incline', 'inclineDumbbells')
    supine = press or m == 'skull'
    ground = m in ('bridge','thrust','floorCrunch','deadBug','reverseCrunch')
    squat = m in ('machineLift','squat','smith','hack','singleSquat','hinge','cableHinge')
    prone = m in ('proneCurl','inclinedRow','tBar')
    hip, spine = Z*92, Z
    if seated:
        hip = Z*51
        if m == 'lumbar': spine=arc(50+40*t)
        if m == 'totalAbs': spine=arc(95-38*t)
        if m == 'inclineMachine': spine=arc(115)
        if m == 'inclineCurl': spine = arc(112)
        if m in ('rearFly','sittingCurl'): spine = arc(38 if m == 'rearFly' else 62)
        if m == 'crunch': spine = arc(90-50*t)
        bench(hip+V(-6,0,-18), hip+V(22,0,-18))
        if m=='lumbar': line(hip+spine*46-X*16-Y*20,hip+spine*46-X*16+Y*20,12)
        if m=='reverseMachine': line(hip+X*18,hip+X*18+Z*45,13)
        if m in ('inclineMachine','pullOver','seatedDip','legPress','kneeExtension','seatedCurl','spread','squeeze','chest','fly','overhead','neutral','arnold','machinePress','inclineCurl'):
            line(hip-X*19, hip-X*19+spine*49, 16)
    elif squat:
        hinge = m in ('hinge','cableHinge')
        shin, thigh = (6,34) if hinge else (24,81)
        knee = Z*8+arc(90-shin*t)*42
        hip = knee+arc(90+thigh*t)*42
        spine = arc(90-(64 if hinge else 33)*t)
        if m == 'hack':
            spine = arc(120)
            hip = V(-39+22*t,0,81-38*t)
            line(V(-51,0,25),V(-112,0,131),8)
            line(hip-X*18,hip-X*18+spine*56,19)
    elif supine:
        hip, spine = Z*51, arc(150 if m in ('incline','inclineDumbbells') else 180)
        if m=='decline': spine=arc(194)
        bench(hip-Z*20+X*19,hip-Z*20)
        line(hip-Z*20,hip-Z*20+spine*73,21)
        line(hip-Z*20+spine*60, V(-60,0,3),6)
    elif prone:
        hip = Z*(68 if m=='proneCurl' else 59)
        spine = arc(180 if m=='proneCurl' else 141)
        bench(hip-Z*19,hip+spine*53-Z*19)
        if m == 'proneCurl': line(hip-Z*19,hip+V(40,0,-19),19)
    elif ground:
        hip, spine = Z*13, arc(180)
        if m in ('bridge','thrust','reverseCrunch'):
            raised = m=='thrust'
            spine = arc(145+35*t if raised else 180+(22 if m=='reverseCrunch' else 27)*t)
            hip = V(-54,0,47 if raised else 13)-spine*54
            if raised: bench(V(-63,0,26),V(-47,0,26))
            if m in ('bridge','thrust'): bar(hip+Z*17,span=42,size=17)
        if m=='floorCrunch': spine=arc(180-34*t)
    elif m=='pushUp':
        spine=arc(159+16*t)
        hip=V(68,0,13)+spine*84
    elif m=='twist':
        hip, spine=Z*14,arc(117)
    elif m=='kneelingCrunch':
        hip,spine=V(-9,0,49),arc(84-58*t)
    elif m in ('pullUp','dip'):
        hip=Z*(76+40*t)
    elif m=='backBench':
        hip=Z*68
        spine=arc(-12+57*t)
        line(hip-Z*12,V(-32,0,3),13)
    elif m=='gluteDrive': spine=arc(58)
    elif m in ('calf','standingCalf'):
        hip=V(17,0,5)-arc(-45*t)*17+Z*84
    elif m=='kickback':
        spine=arc(72)

    shoulder=hip+spine*54
    across=yaw(90+(t*100-50 if m=='twist' else 48*t if m=='rotary' else 0))
    head=shoulder+spine*23
    torso=MOVE if core else BODY
    line(hip,shoulder,24,torso)
    line(hip+spine*29,shoulder,29,torso)
    line(shoulder-across*18,shoulder+across*18,16,torso)
    line(shoulder,head,10,BODY)
    line(head-spine*2,head+spine*2,21,SKIN)
    # A short nose makes the facing direction readable from either side.
    forward=V(spine[2],0,-spine[0])
    line(head+forward*8,head+forward*11,5,SKIN)
    if press:
        center=shoulder+V((17 if m=='bench' else 13)*(1-t)**2,0,16+44*t)
        if m!='inclineDumbbells': bar(center)
    if m=='smith':
        bar(shoulder-X*9+Z*8)
        for sy in (-52,52): line(V(shoulder[0]-9,sy,0),V(shoulder[0]-9,sy,165),4)
    if m=='squat': bar(shoulder+X*23-Z*6,Z,18,16)
    if m in ('pullUp','pulldown'):
        rod=V(12,0,185 if m=='pullUp' else 160-60*t)
        line(rod-Y*55,rod+Y*55,5,METAL)
        if m=='pulldown': cable(rod,V(12,0,180))
    if m=='skull': bar(shoulder+Z*30+arc(182-92*t)*30,span=43,size=15)

    for sign in (-1,1):
        out=Y*sign
        moving=sign==-1
        cross=moving!=alternate
        root=hip+out*10
        ankle=V(0,10*sign,8)
        toe=X
        if seated or supine:
            k=root+X*42
            a=k-Z*43
            if m in ('kneeExtension','seatedCurl'):
                angle=-90+87*t if m=='kneeExtension' else -5-103*t
                a=k+arc(angle)*42
                toe=arc(angle+90)
                pad=a+toe*(9 if m=='kneeExtension' else -9)
                line(pad-out*9,pad+out*9,11)
            if m=='seatedCalf':
                a=V(59,10*sign,5)-arc(-36*t)*17
                k=bend(root,a,Z,42)
                toe=arc(-36*t)
                line(k+Z*10-out*10,k+Z*10+out*10,10)
            if m=='calfPress':
                a=root+arc(-18)*84
                k=root+arc(-18)*42
                toe=arc(78-32*t)
                line(a+toe*17-Z*9,a+toe*17+Z*9,8)
            if m=='totalAbs':
                k=root+arc(26*t)*42
                a=k-Z*42
            if m=='legPress':
                a=root+V(52+28*t,0,19)
                k=bend(root,a,Z,42)
                toe=Z
                line(a+X*6-Z*7,a+X*6+Z*23,8)
            if m in ('spread','squeeze','sittingCurl'):
                opening=t if m=='spread' else 1-t if m=='squeeze' else .7
                toe=yaw(sign*(5+46*opening))
                k=root+toe*42
                a=k-Z*43
                if m!='sittingCurl':
                    pad=k+out*(9 if m=='spread' else -9)
                    line(pad,pad-Z*17,9)
            if m in ('row','singleRow'):
                a=root+V(74,0,-31)
                k=bend(root,a,Z,42)
                toe=arc(65)
            if m=='inversion' and moving:
                toe=V(1,.5*t,.22*t).unit()
                cable(a+toe*16,V(56,-76,8))
            if supine:
                k=k+out*8
                a=k+out*5-Z*42
        elif squat:
            a=ankle
            k=bend(root,a,X,42)
            if m=='singleSquat' and not moving:
                k=root+arc(-68+66*t)*42
                a=k+arc(-66+65*t)*42
        elif prone:
            if m=='proneCurl':
                k=root+X*42
                a=k+arc(5+112*t)*42
                toe=arc(-85+112*t)
                pad=a-toe*8
                line(pad-out*8,pad+out*8,11)
            else:
                a=ankle+X*65
                k=bend(root,a,X,42)
        elif ground or m=='twist':
            a=ankle+X*53
            k=bend(root,a,Z,42)
            if m=='reverseCrunch':
                k=root+arc(90+34*t)*42
                a=k+arc(34*t)*42
                toe=arc(90+34*t)
            if m=='deadBug':
                amount=t if cross else 0
                k=root+arc(90-76*amount)*42
                a=k+arc(-8*amount)*42
                toe=arc(90-65*amount)
        elif m=='pushUp':
            k=root-spine*42
            a=k-spine*42
            toe=arc(-65)
        elif m=='kneelingCrunch':
            k=V(0,sign*10,8)
            a=k-X*42
            toe=X*(-1)
        elif m in ('dip','pullUp'):
            k=root-Z*42
            a=k+arc(202)*42
            line(k-out*10-Z*8,k+out*10-Z*8,9)
        elif m=='backBench':
            k=root+arc(225)*42
            a=k+arc(225)*42
        elif m in ('standingCurl','hipOut','hipIn','hipFront','hipBack','gluteDrive') and moving:
            direction=arc(-90)
            if m in ('hipIn','hipOut'): direction=arc(-86+35*(t if m=='hipOut' else 1-t),out)
            if m=='hipFront': direction=arc(-86+68*t)
            if m=='hipBack': direction=arc(-85-33*t)
            if m=='gluteDrive': direction=arc(-62-68*t)
            k=root+direction*42
            a=k+direction*42
            if m=='hipFront': a=k-Z*42
            if m=='standingCurl': a=k+arc(-94-96*t)*42
            if m=='gluteDrive': a=k+arc(-158+28*t)*42
            pad=a if m in ('standingCurl','gluteDrive') else k
            line(pad-out*9,pad+out*9,12)
        elif m in ('calf','standingCalf'):
            k=root-Z*42
            a=k+(Z*(-42) if moving or m=="standingCalf" else arc(204)*42)
            toe=arc(-45*t) if moving or m=="standingCalf" else arc(-70)
        elif m=='kickback' and moving:
            k=root+arc(-90-33*t)*42
            a=k+arc(-95-33*t)*42
            cable(a,V(83,0,8))
        else:
            k=root-Z*42
            a=k-Z*42
        active=leg and (moving or m not in ('calf','kickback','inversion','singleSquat'))
        color=MOVE if active else BODY
        line(root,k,15,color)
        line(k,a,11,color)
        line(a,a+toe*17,9,MOVE if active else SHOE)

        s=shoulder+across*(18*sign)
        e=None
        h=s+V(10,sign*5,-58)
        pole=V(-1,sign*.55,-1)
        weight=None
        working=not (leg or core)
        if press:
            h=center+out*(18+(13*(1-t) if m=='inclineDumbbells' else 0))
            pole=V(1.35,sign,0)
            if m=='inclineDumbbells': weight=Y
        elif m=='inclineMachine':
            h=s+V(16+32*t,0,-1+35*t)
            line(h-out*7,h+out*7,5,METAL)
        elif m=='reverseMachine':
            h=s+yaw(sign*(5+84*t))*57
            pole=out-Z*.3
            line(h-Z*8,h+Z*8,5,METAL)
        elif m=='pullOver':
            e=s+arc(104-177*t)*30
            h=e+arc(178-177*t)*30
            line(e-out*9,e+out*9,11)
        elif m=='traction':
            h=s+V(10,sign*10,56-53*t)
            pole=out-X*.6
            line(h-out*10,h+out*10,5,METAL)
        elif m=='seatedDip':
            h=s+V(12,sign*5,-16-41*t)
            line(h-X*9,h+X*9,6,METAL)
        elif m in ('lumbar','backBench','totalAbs','rotary'):
            h=shoulder+forward*19-across*(sign*6)-spine*10
            if m=='rotary': h=shoulder+yaw(48*t)*27+across*(sign*19)
            pole=out-spine
        elif m=='machineLift':
            h=s+V(0,sign*8,-59)
            line(h-X*11,h+X*11,5,METAL)
        elif m=='standingCalf':
            h=s+X*15
            line(s+Z*10-X*10,s+Z*10+X*10,11)
        elif m in ('hipFront','hipBack','hipIn','hipOut','standingCurl','gluteDrive'):
            h=s+V(35,0,-18)
            line(h,V(h[0],h[1],3),4)
        elif m=='skull':
            e=s+Z*30
            h=e+arc(182-92*t)*30
        elif m in ('overhead','neutral','arnold','machinePress'):
            axis=yaw(sign*(90*t if m=='arnold' else 27 if m=='neutral' else 78))
            e=s+arc(-9+96*t,axis)*30
            h=e+Z*30
            weight=yaw(90 if m=='overhead' else 0 if m=='neutral' else 90+180*t)
            if m=='machinePress':
                weight=None
                line(h,V(-18,sign*56,124),5)
                line(h-Y*8,h+Y*8,5,METAL)
        elif m in ('chest','row','lowRow','highRow','singleRow','pallof'):
            reach=t if m in ('chest','pallof') else 1-t
            h=shoulder+V(14+43*reach,sign*(3 if m=='pallof' else 21),-9 if m in ('chest','highRow','pallof') else -17)
            if m=='highRow': pole=V(-1,sign,-.05)
            if m=='singleRow' and not moving:
                h=k-X*17+Z*6
                working=False
            elif m=='pallof':
                if moving: cable(h,V(24,93,136))
            elif m in ('row','singleRow'): cable(h,V(106,0,66))
            else:
                line(h-Z*8,h+Z*8,4,METAL)
                line(h-Z*8,V(29,sign*29,23),4)
        elif m in ('fly','cableFly','rearFly'):
            if m=='rearFly':
                axis=(spine*(-0.15)+V(.52,0,-.85)*cos(t*1.50)+out*sin(t*1.50)).unit()
                weight=X
            else:
                axis=yaw(sign*(80-95*t))
            h=s+axis*57
            pole=out-Z*.45
            if m=='cableFly': cable(h,V(-41,sign*86,149))
            if m=='fly':
                line(h-Z*9,h+Z*9,4,METAL)
                line(h+Z*9,s+Z*33,4)
        elif m in ('lateral','cableRaise','delts'):
            axis=yaw(78*sign)
            e=s+arc(-79+79*t,axis)*30
            h=e+(X*30 if m=='delts' else arc(-85+79*t,axis)*30)
            if m=='lateral': weight=X
            if m=='cableRaise': cable(h,V(0,-sign*39,5))
            if m=='delts': line(e+V(-6,0,-5),e+V(8,0,-5),10)
        elif m=='facePull':
            h=shoulder+V(55-45*t,sign*(6+19*t),5+17*t)
            pole=out-X*.4
            cable(h,V(96,0,169))
        elif m in ('pulldown','pullUp'):
            h=rod+out*38
            pole=out-Z-X*.55
        elif m in ('inclinedRow','tBar'):
            h=s+V(-4+23*t,0,-59+43*t)
            pole=X+Z*.65+out*.4
            if m=='inclinedRow': weight=Y
            else: line(h,V(58,0,4),5,METAL)
        elif m=='shrug':
            s=s+Z*(9*t)
            e=s+V(1,sign*4,-30)
            h=e-Z*30
            weight=X
        elif m=='sweep':
            e=s+arc(-5-65*t)*30
            h=e+arc(-14-65*t)*30
            cable(h,V(86,0,188))
        elif m in ('curl','cableCurl','awayCurl','sittingCurl','inclineCurl','armExtension','preacher'):
            upper=-108 if m=='awayCurl' else -47 if m in ('armExtension','preacher') else -87
            if m=='sittingCurl' and not moving:
                h=k-X*17+Z*6
                working=False
            else:
                e=s+arc(upper)*30
                flex=1-t if m=='armExtension' else t
                h=e+arc(upper+6+129*flex)*30
                if m in ('cableCurl','awayCurl'): cable(h,V(-62 if m=='awayCurl' else 61,sign*20,5))
                elif m in ('preacher','armExtension'):
                    line(s-Z*14,e-Z*10,12)
                    line(h-Y*6,h+Y*6,5,METAL)
                else: weight=arc(upper+6+129*flex+90) if m=='curl' else Y
        elif m in ('pushdown','singlePush'):
            if m=='singlePush' and not moving: working=False
            else:
                e=s+arc(-84)*30
                h=e+arc(18-101*t)*30
                cable(h,V(41,0,191))
        elif m=='triceps':
            e=s+arc(99)*30
            h=e+arc(222-129*t)*26-out*14
            if moving: bar(h+Y*4,Z,15,14)
        elif m=='dip':
            h=V(6,sign*25,111)
            line(h-X*18,h+X*18,6,METAL)
            line(h+X*18,V(24,sign*25,3),5)
        elif m=='pushUp':
            h=V(-54,sign*24,5)
            pole=X+out*.65
        elif m in ('calf','singleSquat','kickback'):
            h=V(42,sign*18,116)
            line(h+Z*13,V(42,sign*18,3),4)
        elif m=='squat': h=shoulder+V(23,sign*7,-6)
        elif m=='smith': h=shoulder+V(-9,sign*36,8)
        elif m=='hack': h=s+X*10+Z*8
        elif m=='hinge':
            e=s+arc(-78-23*t)*30
            h=e+arc(-78-23*t)*30
            weight=Y
        elif m=='cableHinge':
            h=hip+V(16-20*t,sign*4,-2)
            cable(h,V(-85,0,7))
        elif m=='proneCurl': h=s+V(-22,sign*5,-16)
        elif m in ('bridge','thrust','reverseCrunch'):
            h=s+V(54,sign*9,-6)
            if m=='thrust': h=hip+V(0,sign*21,17)
            pole=out
        elif m=='deadBug':
            h=s+arc(90+(0 if cross else 79*t))*60
        elif m=='twist':
            h=shoulder+yaw(100*t-50)*41+across*(sign*5)-Z*20
            if moving: bar(h+across*5,across,15,15)
        elif m in ('crunch','floorCrunch','kneelingCrunch'):
            h=s+spine*17+forward*7
            pole=forward-spine
            if m=='kneelingCrunch': cable(h,V(76,0,139))
        elif seated:
            h=s+V(16,sign*2,-49)
        if e is None: e=bend(s,h,pole)
        for delta, length in ((e-s,30),(h-e,30),(k-root,42),(a-k,42)):
            assert abs(sqrt(delta.dot(delta))-length)<1.25, (m,t,sign,delta)
        color=MOVE if working or m=='deadBug' and not cross else BODY
        line(s,e,11,color)
        line(e,h,8,color)
        line(h,h,10,SKIN)
        if weight is not None: bar(h,weight,16,13)
    return [[round(value,2) for value in row] for row in lines]


def bake(source):
    names=sorted(set(re.findall(r'\], \.(\w+), "',source)))
    result={}
    for m in names+['deadBugOther']:
        frames=[pose('deadBug' if m=='deadBugOther' else m,i/16,m=='deadBugOther') for i in range(17)]
        assert all(len(f)==len(frames[0]) for f in frames),m
        assert frames[0]!=frames[-1],m
        for before, after in zip(frames,frames[1:]):
            for a,b in zip(before,after):
                assert a[6:]==b[6:] and max(abs(x-y) for x,y in zip(a,b))<16, (m,a,b)
        result[m]=frames
    return result


if __name__=='__main__':
    data=bake(Path(sys.argv[1]).read_text())
    output=Path(sys.argv[2])
    output.parent.mkdir(exist_ok=True,parents=True)
    output.write_text(json.dumps(data,separators=(',',':'),allow_nan=False))
