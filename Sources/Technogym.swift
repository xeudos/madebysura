import Foundation

/// Product names stay separate so stack and plate loads never overwrite each other.
enum Technogym {
    struct Station {
        let name: String
        let group: MuscleGroup
        let movement: String
        let aliases: String
    }

    static let stations: [Station] = {
        var list: [Station] = []
        let series = ["7":"Selection 700", "9":"Selection 900", "A":"Artis", "B":"Biostrength", "P":"Pure Strength"]
        func add(_ lines: String, _ model: String, _ group: MuscleGroup, _ movement: String, _ aliases: String = "") {
            for code in lines {
                let name = (series[String(code)].map { $0 + " " } ?? "") + model
                list.append(Station(name: name, group: group, movement: movement, aliases: aliases))
            }
        }
        add("79ABP","Leg Extension",.legs,"Leg extension")
        add("79AB","Leg Curl",.legs,"Seated leg curl")
        add("9","Prone Leg Curl",.legs,"Prone leg curl")
        add("P","Standing Leg Curl",.legs,"Standing leg curl")
        add("7","Dual Leg Curl / Extension · Curl",.legs,"Seated leg curl")
        add("7","Dual Leg Curl / Extension · Extension",.legs,"Leg extension")
        add("9","Standing Calf",.legs,"Standing calf machine","calf raise")
        add("P","Seated Calf",.legs,"Seated calf machine","calf raise")
        add("P","Calf",.legs,"Calf press","calf raise")
        add("79ABP","Leg Press",.legs,"Leg press")
        add("P","Linear Leg Press",.legs,"Leg press")
        add("P","Hack Squat",.legs,"Hack squat machine")
        add("P","Belt Squat",.legs,"Goblet squat")
        add("A","Squat",.legs,"Hack squat machine")
        add("9AB","Abductor",.glutes,"Hip abduction")
        add("9AB","Adductor",.glutes,"Hip adduction")
        add("7","Dual Abductor / Adductor · Out",.glutes,"Hip abduction")
        add("7","Dual Abductor / Adductor · In",.glutes,"Hip adduction")
        add("P","Standing Abductor",.glutes,"Standing hip abduction")
        add("9P","Hip Thrust",.glutes,"Hip thrust machine")
        add("9","Glute Press",.glutes,"Glute press")
        add("P","Rear Kick",.glutes,"Glute press")
        add("P","Deadlift",.legs,"Machine deadlift")
        add("79A","Multi Hip · Extension",.glutes,"Hip extension machine")
        add("79A","Multi Hip · Flexion",.legs,"Hip flexion machine")
        add("79A","Multi Hip · Abduction",.glutes,"Standing hip abduction")
        add("79A","Multi Hip · Adduction",.glutes,"Standing hip adduction")
        add("79ABP","Chest Press",.chest,"Chest press machine")
        add("P","Wide Chest Press",.chest,"Chest press machine")
        add("P","Incline Chest Press",.chest,"Incline chest machine")
        add("9AB","Pectoral",.chest,"Pec fly machine")
        add("7","Dual Pectoral / Reverse Fly · Chest",.chest,"Pec fly machine")
        add("7","Dual Pectoral / Reverse Fly · Rear delts",.shoulders,"Reverse fly machine")
        add("9B","Reverse Fly",.shoulders,"Reverse fly machine")
        add("9","Multi Flight · Chest",.chest,"Pec fly machine")
        add("9","Multi Flight · Rear delts",.shoulders,"Reverse fly machine")
        add("9","Multi Flight · Lateral raise",.shoulders,"Delts machine")
        add("79ABP","Shoulder Press",.shoulders,"Machine shoulder press")
        add("79","Delts Machine",.shoulders,"Delts machine")
        add("A","Rear Delt Row",.shoulders,"Upper back machine")
        add("79ABP","Low Row",.back,"Low row machine")
        add("9","Upper Back",.back,"Upper back machine")
        add("P","Row",.back,"Upper back machine")
        add("P","Pullover",.back,"Pullover machine")
        add("79A","Lat Machine",.back,"Lat pulldown")
        add("79AB","Vertical Traction",.back,"Vertical traction","lat pulldown")
        add("P","Pulldown",.back,"Vertical traction","lat machine")
        add("9","Pulley",.back,"Seated cable row")
        add("79AB","Lower Back",.back,"Back extension machine","lumbar extension")
        add("9AB","Arm Curl",.biceps,"Preacher curl machine","biceps")
        add("P","Biceps",.biceps,"Preacher curl machine","arm curl")
        add("9B","Arm Extension",.triceps,"Arm extension machine","triceps")
        add("P","Seated Dip",.triceps,"Seated dip machine")
        add("79","Abdominal Crunch",.core,"Abdominal crunch machine")
        add("9AB","Total Abdominal",.core,"Total abdominal")
        add("9A","Rotary Torso",.core,"Rotary torso","rotation")
        add("-","Easy Chin Dip · Pull-up",.back,"Assisted pull-up")
        add("-","Easy Chin Dip · Dip",.triceps,"Assisted dip machine")
        add("-","Olympic Decline Bench",.chest,"Decline bench press")
        add("-","Lower Back Bench",.back,"Back extension bench")
        return list
    }()

    static let index = Dictionary(uniqueKeysWithValues: stations.map { ($0.name.lowercased(), $0) })
    static func station(_ name: String) -> Station? { index[name.lowercased()] }
    static let exercises = stations.map {
        Exercise(name: $0.name, weight: 0, kind: $0.movement.hasPrefix("Assisted") ? .assist : .total, group: $0.group)
    }

    static let cableNames = "Dual Adjustable Pulley Performance Fitness Cable Tower High Low Pulley Cable Crossover Cable Station 4 5 8 12 16 Evolution Kinesis Personal Unica"
    static func keywords(_ name: String) -> String {
        if let item = station(name) { return "Technogym " + item.movement + " " + item.aliases }
        let key = name.lowercased()
        if key.contains("cable") || ["rope pushdown","face pull","pallof press","straight-arm pulldown","lat pulldown"].contains(key) {
            return "Technogym " + cableNames
        }
        if key.contains("bench press") { return "Technogym Olympic Bench Personal Rack Personal" }
        return ""
    }

    static let cardio: [String] = {
        let common = ["Run","Climb","Bike","Recline","Synchro","Vario"]
        return common.map { "Artis " + $0 } + (common + ["Top"]).map { "Excite+ " + $0 } +
            ["Technogym Run","Technogym Bike","Technogym Ride","Skillrun","Skillmill","Skillrow","Skillup","Skillbike",
             "Run Personal","Recline Personal","Cross Personal","Bike Personal","Technogym MyRun","Technogym Cycle",
             "Group Cycle Ride","Group Cycle Connect"]
    }()
}
