import Foundation

struct ExerciseTechnique {
    enum Motion: String, CaseIterable {
        case standingCurl, standingCalf, seatedCalf, calfPress, hipOut, hipIn, hipBack, hipFront
        case gluteDrive, machineLift, inclineMachine, reverseMachine, pullOver, traction
        case lumbar, seatedDip, totalAbs, rotary, decline, backBench
        case hack, smith, cableFly, neutral, arnold, lowRow, singleRow, highRow, singlePush
        case legPress, kneeExtension, proneCurl, seatedCurl, squat, singleSquat, hinge
        case spread, squeeze, bridge, thrust, kickback, bench, incline
        case inclineDumbbells, cableCurl, awayCurl, cableRaise, cableHinge, machinePress, delts, tBar
        case chest, fly, pushUp, overhead, lateral, rearFly, facePull
        case pulldown, pullUp, row, inclinedRow, shrug, sweep, curl
        case inclineCurl, preacher, sittingCurl, pushdown, triceps, skull, armExtension
        case dip, crunch, kneelingCrunch, floorCrunch, twist, reverseCrunch, deadBug
        case pallof, inversion, calf
    }

    let motion: Motion
    let cue: String

    static func forExercise(_ name: String) -> Self? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return guides[(Technogym.station(key)?.movement ?? key).lowercased()]
    }

    private static let guides: [String: Self] = {
        var result: [String: Self] = [:]
        func add(_ names: [String], _ motion: Motion, _ cue: String) {
            for name in names { result[name.lowercased()] = Self(motion: motion, cue: cue) }
        }
        add(["Leg press"], .legPress, "Press the platform away with your whole foot. Return with your hips against the pad.")
        add(["Leg extension"], .kneeExtension, "Keep your thighs on the seat. Straighten your knees to lift the pad, then lower slowly.")
        add(["Prone leg curl"], .proneCurl, "Keep your hips against the bench. Curl your heels toward your glutes.")
        add(["Seated leg curl"], .seatedCurl, "Keep your thighs under the pad. Curl your heels down and back under the seat.")
        add(["Goblet squat"], .squat, "Bend at the hips and knees, keeping your feet planted. Stand back up through the whole foot.")
        add(["Smith machine squat"], .smith, "Bend at the hips and knees, keeping your feet planted. Stand back up through the whole foot.")
        add(["Hack squat machine"], .hack, "Bend at the hips and knees, keeping your feet planted. Stand back up through the whole foot.")
        add(["Single-leg squat"], .singleSquat, "Lower on your standing leg with your knee tracking over your toes. Use support if needed.")
        add(["Romanian deadlift (dumbbells)"], .hinge, "Keep a soft bend in your knees and send your hips back. Stand tall by bringing your hips forward.")
        add(["Cable pull-through"], .cableHinge, "Keep a soft bend in your knees and send your hips back. Stand tall by bringing your hips forward.")
        add(["Hip abduction"], .spread, "Keep your pelvis against the seat and move your knees apart under control.")
        add(["Hip adduction"], .squeeze, "Keep your pelvis against the seat and bring your knees together under control.")
        add(["Glute bridge"], .bridge, "Drive through your feet to lift your hips. Finish with your ribs down and lower under control.")
        add(["Hip thrust machine"], .thrust, "Drive through your feet to lift your hips. Finish with your ribs down and lower under control.")
        add(["Cable kickback"], .kickback, "Keep your pelvis facing forward and move your working leg back from the hip.")
        add(["Barbell bench press"], .bench, "Lower the bar to your chest. Press up and slightly back over your shoulders. Keep both hands fixed on the bar.")
        add(["Incline barbell bench press", "Incline bench press"], .incline, "Lower the weight toward your chest with wrists over elbows. Press up while keeping your upper back supported.")
        add(["Incline dumbbell press"], .inclineDumbbells, "Lower the weight toward your chest with wrists over elbows. Press up while keeping your upper back supported.")
        add(["Chest press machine"], .chest, "Set the handles near chest height. Press forward while keeping your back against the pad.")
        add(["Pec fly machine"], .fly, "Keep a soft bend in your elbows. Bring your arms together in an arc in front of your chest.")
        add(["Cable fly"], .cableFly, "Keep a soft bend in your elbows. Bring your arms together in an arc in front of your chest.")
        add(["Push-up"], .pushUp, "Keep your body in a straight line. Bend your elbows to lower your chest, then press the floor away.")
        add(["Seated dumbbell press"], .overhead, "Start at shoulder height and press overhead. Keep your ribs down as you lower.")
        add(["Neutral-grip seated press"], .neutral, "Start at shoulder height and press overhead. Keep your ribs down as you lower.")
        add(["Machine shoulder press"], .machinePress, "Start at shoulder height and press overhead. Keep your ribs down as you lower.")
        add(["Arnold press"], .arnold, "Start with palms facing you. Rotate them forward as you press overhead, then reverse the motion.")
        add(["Lateral raise"], .lateral, "Lead with your elbows as you raise your arms out to the sides. Lower without swinging.")
        add(["Delts machine"], .delts, "Lead with your elbows as you raise your arms out to the sides. Lower without swinging.")
        add(["Cable lateral raise"], .cableRaise, "Lead with your elbows as you raise your arms out to the sides. Lower without swinging.")
        add(["Seated rear delt fly"], .rearFly, "Keep your torso still and sweep your arms out to the sides with a soft elbow bend.")
        add(["Face pull"], .facePull, "Pull the rope toward eye level. Let your hands separate on either side of your face.")
        add(["Lat pulldown"], .pulldown, "Pull the bar toward your upper chest and drive your elbows down. Let your arms extend slowly.")
        add(["Assisted pull-up"], .pullUp, "Pull your elbows toward your sides to lift yourself. Lower slowly until your arms extend.")
        add(["Seated cable row"], .row, "Pull the handle toward your torso by driving your elbows back. Keep your chest still.")
        add(["Upper back machine"], .highRow, "Pull the handle toward your torso by driving your elbows back. Keep your chest still.")
        add(["Single-arm cable row"], .singleRow, "Pull the handle toward your torso by driving your elbows back. Keep your chest still.")
        add(["Low row machine"], .lowRow, "Pull the handle toward your torso by driving your elbows back. Keep your chest still.")
        add(["Incline dumbbell row"], .inclinedRow, "Keep your chest supported. Pull your elbows back and lower the weight until your arms extend.")
        add(["Chest-supported T-bar row"], .tBar, "Keep your chest supported. Pull your elbows back and lower the weight until your arms extend.")
        add(["Dumbbell shrug"], .shrug, "Lift your shoulders straight toward your ears, then lower. Keep your elbows straight.")
        add(["Straight-arm pulldown"], .sweep, "Keep a slight elbow bend and sweep the handle down toward your thighs.")
        add(["Hammer curl"], .curl, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Cable face-away curl"], .awayCurl, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Cable curl"], .cableCurl, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Incline dumbbell curl"], .inclineCurl, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Preacher curl machine"], .preacher, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Concentration curl"], .sittingCurl, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Rope pushdown"], .pushdown, "Keep your elbows at your sides. Straighten your arms to press the handle down.")
        add(["Single-arm cable pushdown"], .singlePush, "Keep your elbows at your sides. Straighten your arms to press the handle down.")
        add(["Overhead triceps extension"], .triceps, "Keep your upper arms still. Bend and straighten at the elbows to move the weight.")
        add(["EZ-bar skull crusher"], .skull, "Keep your upper arms still. Bend and straighten at the elbows to move the weight.")
        add(["Arm extension machine"], .armExtension, "Keep your upper arms on the pad and extend through your elbows. Return slowly.")
        add(["Assisted dip machine"], .dip, "Bend your elbows to lower yourself. Press through the handles to return to the start.")
        add(["Abdominal crunch machine"], .crunch, "Bring your ribs toward your pelvis. Return slowly without pulling with your arms.")
        add(["Cable crunch"], .kneelingCrunch, "Bring your ribs toward your pelvis. Return slowly without pulling with your arms.")
        add(["Abdominal crunch"], .floorCrunch, "Bring your ribs toward your pelvis. Return slowly without pulling with your arms.")
        add(["Russian twist"], .twist, "Rotate your rib cage from side to side while keeping your hips steady.")
        add(["Reverse crunch"], .reverseCrunch, "Curl your pelvis toward your ribs. Lower without swinging your legs.")
        add(["Dead bug"], .deadBug, "Lower one arm and the opposite leg. Keep your lower back steady and alternate sides.")
        add(["Pallof press"], .pallof, "Press the handle straight out from your chest. Keep your torso facing forward against the cable’s pull.")
        add(["Ankle inversion (cable)", "Cable inversion"], .inversion, "Keep your shin still and turn the sole of your foot inward. Use the range and load in your rehab plan.")
        add(["Single-leg calf raise"], .calf, "Use support for balance. Lift your heel and lower it slowly with your weight over the forefoot.")
        add(["Standing leg curl"], .standingCurl, "Keep your thigh still. Curl one heel toward your glutes, then lower slowly.")
        add(["Standing calf machine"], .standingCalf, "Lift your heels together and lower under control.")
        add(["Seated calf machine"], .seatedCalf, "Keep your forefeet planted and raise the knee pad by lifting your heels.")
        add(["Calf press"], .calfPress, "Keep the knees steady and press the platform away through the balls of your feet.")
        add(["Standing hip abduction"], .hipOut, "Stand tall and move one leg out to the side against the pad.")
        add(["Standing hip adduction"], .hipIn, "Draw the working leg inward while keeping your pelvis steady.")
        add(["Hip extension machine"], .hipBack, "Press the thigh pad backward without arching your back.")
        add(["Hip flexion machine"], .hipFront, "Bring your knee forward and up against the pad. Lower slowly.")
        add(["Glute press"], .gluteDrive, "Keep your hips level and press one foot back against the platform.")
        add(["Machine deadlift"], .machineLift, "Keep the handles close. Extend your hips and knees together and return slowly.")
        add(["Incline chest machine"], .inclineMachine, "Keep your back on the pad and push the handles forward and upward.")
        add(["Reverse fly machine"], .reverseMachine, "Keep your chest supported. Sweep your arms apart with a small bend in the elbows.")
        add(["Pullover machine"], .pullOver, "Keep your ribs down and draw the elbow pads down toward your sides.")
        add(["Vertical traction"], .traction, "Pull the handles down toward your shoulders, then slowly extend your arms.")
        add(["Back extension machine"], .lumbar, "Keep your hips seated. Press into the back pad until upright, then return slowly.")
        add(["Seated dip machine"], .seatedDip, "Keep your shoulders down and press the handles toward your hips.")
        add(["Total abdominal"], .totalAbs, "Bring your ribs and knees toward one another, then return slowly.")
        add(["Rotary torso"], .rotary, "Rotate against the pads and return slowly. Repeat on the other side.")
        add(["Decline bench press"], .decline, "Secure your legs. Lower the bar toward your chest, then press up over your shoulders.")
        add(["Back extension bench"], .backBench, "Hinge at your hips and return until your body is in a straight line.")
        return result
    }()
}
