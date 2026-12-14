import Foundation

struct ExerciseTechnique {
    enum Motion {
        case up, down, pull, push, open, close, arcUp, arcDown, arcForward, turn
    }

    let motion: Motion
    let cue: String

    static func forExercise(_ name: String) -> Self? {
        guides[name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()]
    }

    private static let guides: [String: Self] = {
        var result: [String: Self] = [:]
        func add(_ names: [String], _ motion: Motion, _ cue: String) {
            for name in names { result[name.lowercased()] = Self(motion: motion, cue: cue) }
        }
        add(["Leg press"], .push, "Press the platform away with your whole foot. Return with your hips against the pad.")
        add(["Leg extension"], .arcUp, "Keep your thighs on the seat. Straighten your knees to lift the pad, then lower slowly.")
        add(["Prone leg curl"], .arcUp, "Keep your hips against the bench. Curl your heels toward your glutes.")
        add(["Seated leg curl"], .arcDown, "Keep your thighs under the pad. Curl your heels down and back under the seat.")
        add(["Hack squat machine", "Smith machine squat", "Goblet squat"], .down, "Bend at the hips and knees, keeping your feet planted. Stand back up through the whole foot.")
        add(["Single-leg squat"], .down, "Lower on your standing leg with your knee tracking over your toes. Use support if needed.")
        add(["Romanian deadlift (dumbbells)", "Cable pull-through"], .arcForward, "Keep a soft bend in your knees and send your hips back. Stand tall by bringing your hips forward.")
        add(["Hip abduction"], .open, "Keep your pelvis against the seat and move your knees apart under control.")
        add(["Hip adduction"], .close, "Keep your pelvis against the seat and bring your knees together under control.")
        add(["Glute bridge", "Hip thrust machine"], .up, "Drive through your feet to lift your hips. Finish with your ribs down and lower under control.")
        add(["Cable kickback"], .pull, "Keep your pelvis facing forward and move your working leg back from the hip.")
        add(["Barbell bench press", "Incline barbell bench press", "Incline bench press", "Incline dumbbell press"], .up, "Lower the weight toward your chest with wrists over elbows. Press up while keeping your upper back supported.")
        add(["Chest press machine"], .push, "Set the handles near chest height. Press forward while keeping your back against the pad.")
        add(["Pec fly machine", "Cable fly"], .close, "Keep a soft bend in your elbows. Bring your arms together in an arc in front of your chest.")
        add(["Push-up"], .up, "Keep your body in a straight line. Bend your elbows to lower your chest, then press the floor away.")
        add(["Seated dumbbell press", "Neutral-grip seated press", "Machine shoulder press"], .up, "Start at shoulder height and press overhead. Keep your ribs down as you lower.")
        add(["Arnold press"], .up, "Start with palms facing you. Rotate them forward as you press overhead, then reverse the motion.")
        add(["Lateral raise", "Delts machine", "Cable lateral raise"], .open, "Lead with your elbows as you raise your arms out to the sides. Lower without swinging.")
        add(["Seated rear delt fly"], .open, "Keep your torso still and sweep your arms out to the sides with a soft elbow bend.")
        add(["Face pull"], .pull, "Pull the rope toward eye level. Let your hands separate on either side of your face.")
        add(["Lat pulldown"], .down, "Pull the bar toward your upper chest and drive your elbows down. Let your arms extend slowly.")
        add(["Assisted pull-up"], .up, "Pull your elbows toward your sides to lift yourself. Lower slowly until your arms extend.")
        add(["Low row machine", "Seated cable row", "Single-arm cable row", "Upper back machine"], .pull, "Pull the handle toward your torso by driving your elbows back. Keep your chest still.")
        add(["Incline dumbbell row", "Chest-supported T-bar row"], .up, "Keep your chest supported. Pull your elbows back and lower the weight until your arms extend.")
        add(["Dumbbell shrug"], .up, "Lift your shoulders straight toward your ears, then lower. Keep your elbows straight.")
        add(["Straight-arm pulldown"], .arcDown, "Keep a slight elbow bend and sweep the handle down toward your thighs.")
        add(["Hammer curl", "Cable face-away curl", "Concentration curl", "Preacher curl machine", "Incline dumbbell curl", "Cable curl"], .arcUp, "Keep your upper arm still while bending your elbow. Lower the weight slowly.")
        add(["Rope pushdown", "Single-arm cable pushdown"], .down, "Keep your elbows at your sides. Straighten your arms to press the handle down.")
        add(["Overhead triceps extension", "EZ-bar skull crusher"], .arcUp, "Keep your upper arms still. Bend and straighten at the elbows to move the weight.")
        add(["Arm extension machine"], .arcDown, "Keep your upper arms on the pad and extend through your elbows. Return slowly.")
        add(["Assisted dip machine"], .up, "Bend your elbows to lower yourself. Press through the handles to return to the start.")
        add(["Abdominal crunch machine", "Abdominal crunch", "Cable crunch"], .arcForward, "Bring your ribs toward your pelvis. Return slowly without pulling with your arms.")
        add(["Russian twist"], .turn, "Rotate your rib cage from side to side while keeping your hips steady.")
        add(["Reverse crunch"], .arcUp, "Curl your pelvis toward your ribs. Lower without swinging your legs.")
        add(["Dead bug"], .open, "Lower one arm and the opposite leg. Keep your lower back steady and alternate sides.")
        add(["Pallof press"], .push, "Press the handle straight out from your chest. Keep your torso facing forward against the cable’s pull.")
        add(["Ankle inversion (cable)", "Cable inversion"], .turn, "Keep your shin still and turn the sole of your foot inward. Use the range and load in your rehab plan.")
        add(["Single-leg calf raise"], .up, "Use support for balance. Lift your heel and lower it slowly with your weight over the forefoot.")
        return result
    }()
}
