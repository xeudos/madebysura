import SwiftUI
import Combine
import AVFoundation

/// Runs a strength session: Get ready → set (open-ended, tap "Set done") → rest → Get ready → next set.
/// Rest between sets comes from each exercise; switching exercises uses the routine's longer rest.
@MainActor
final class GymSession: ObservableObject {
    enum Step: Equatable {
        case getReady(item: Int, set: Int)
        case lift(item: Int, set: Int)
        /// Rest after finishing `set` of `item`.
        case rest(item: Int, set: Int)
        case chooseNext(after: Int)
        case done
    }

    let title: String
    let gym: GymLocation
    let getReady: Int
    @Published private(set) var items: [PlannedExercise]
    @Published private(set) var logs: [ExerciseLog]
    @Published private(set) var step: Step = .getReady(item: 0, set: 1)
    @Published private(set) var remaining = 0
    @Published private(set) var stepDuration = 0
    @Published private(set) var liftSeconds = 0
    @Published private(set) var running = false
    @Published private(set) var started = false
    @Published private(set) var log: SessionLog?
    var onWeightChange: (@MainActor (UUID, Double, Bool) -> Void)?

    private let cue: CueMode
    private let countdownSeconds: Int
    private let haptics: Bool
    private let awake: Bool
    private let guide = AudioGuide()
    private let lockID = UUID()
    private var lockEnabled = false

    func lockVisibility(background: Bool) {
        guard lockEnabled else { return }
        refresh()
        LockScreen.shared.visibility(lockID, background: background)
    }

    private var timer: Timer?
    private var stepStart: Date?
    private var carried = 0.0
    /// Where the current step starts inside the rendered audio track.
    private var trackOffset = 0.0
    private var lastCue = ""
    private var observer: NSObjectProtocol?
    private let startDate = Date()

    init(title: String, items: [PlannedExercise], gym: GymLocation, getReady: Int,
         cue: CueMode, countdownSeconds: Int, haptics: Bool, awake: Bool) {
        self.title = title
        self.items = items
        self.gym = gym
        self.getReady = 5
        self.cue = cue
        self.countdownSeconds = countdownSeconds
        self.haptics = haptics
        self.awake = awake
        logs = items.map { item in
            ExerciseLog(exerciseID: item.exercise.id, name: item.exercise.displayName(alternative: item.alternative),
                        kind: item.exercise.displayKind(alternative: item.alternative), isRehab: item.isRehab, sets: [])
        }
    }

    // MARK: Read-outs

    var currentItem: Int? {
        switch step {
        case .getReady(let item, _), .lift(let item, _): return item
        case .rest(let item, let set):
            return set >= items[item].exercise.sets ? (item + 1 < items.count ? item + 1 : nil) : item
        case .chooseNext, .done: return nil
        }
    }
    /// The exercise and set coming up (or being done right now).
    var upcoming: (item: Int, set: Int)? {
        switch step {
        case .getReady(let item, let set), .lift(let item, let set): return (item, set)
        case .rest(let item, let set): return nextSet(after: item, set: set)
        case .chooseNext, .done: return nil
        }
    }
    var totalSets: Int { items.reduce(0) { $0 + max(1, $1.exercise.sets) } }
    var doneSets: Int { logs.reduce(0) { $0 + $1.sets.count } }
    var isTimed: Bool {
        switch step {
        case .getReady, .rest: return true
        default: return false
        }
    }
    var phaseProgress: Double {
        guard isTimed, stepDuration > 0 else { return 0 }
        return min(1, max(0, 1 - Double(remaining) / Double(stepDuration)))
    }
    var elapsedTotal: Int { Int(Date().timeIntervalSince(startDate)) }

    func weight(_ item: Int) -> Double {
        items[item].exercise.weight(at: gym, alternative: items[item].alternative && items[item].exercise.hasAlternative)
    }
    func weightText(_ item: Int) -> String {
        items[item].exercise.displayKind(alternative: items[item].alternative).format(weight(item))
    }
    func name(_ item: Int) -> String { items[item].exercise.displayName(alternative: items[item].alternative) }
    /// Swapping is only possible before the first set of that exercise is logged.
    func canSwap(_ item: Int) -> Bool { items[item].exercise.hasAlternative && logs[item].sets.isEmpty }

    private func nextSet(after item: Int, set: Int) -> (item: Int, set: Int)? {
        if set < max(1, items[item].exercise.sets) { return (item, set + 1) }
        if item + 1 < items.count { return (item + 1, 1) }
        return nil
    }

    // MARK: Control

    func start() {
        guard !started, !items.isEmpty else { return }
        started = true
        lockEnabled = LockMode.current == .notification || (LockMode.current == .player && cue != .off)
        guide.mode = cue
        guide.countdownSeconds = countdownSeconds
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.pause() }
        }
        UIApplication.shared.isIdleTimerDisabled = awake
        let newTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
        if items.count > 1 {
            // Pick which exercise to start with (e.g. when a machine is taken).
            step = .chooseNext(after: -1)
            running = false
        } else {
            enterLift(item: 0, set: 1)
        }
    }

    func finishSet() {
        guard running, case .lift(let item, let set) = step else { return }
        logs[item].name = name(item)
        logs[item].kind = items[item].exercise.displayKind(alternative: items[item].alternative)
        logs[item].sets.append(SetLog(reps: items[item].exercise.reps, weight: weight(item)))
        guard let next = nextSet(after: item, set: set) else { finish(); return }
        if next.item == item {
            enterRest(item: item, set: set, seconds: items[item].exercise.rest)
        } else {
            advanceAfterRest(item: item, next: next)
        }
    }

    func skip() {
        switch step {
        case .getReady(let item, let set):
            guide.pause()
            enterLift(item: item, set: set, playTone: true)
        case .rest(let item, let set):
            guide.pause()
            guard let next = nextSet(after: item, set: set) else { finish(); return }
            advanceAfterRest(item: item, next: next)
        case .lift: finishSet()
        case .chooseNext, .done: break
        }
    }

    var isChoosing: Bool {
        if case .chooseNext = step { return true }
        return false
    }

    var remainingChoices: [Int] {
        guard case .chooseNext(let previous) = step else { return [] }
        return Array(items.indices.dropFirst(previous + 1))
    }

    /// Correct the weight you actually used, e.g. on the summary. Updates every logged set
    /// of that exercise and the weight you start with next time.
    func adjustLoggedWeight(_ item: Int, by delta: Double) {
        guard logs.indices.contains(item), !logs[item].sets.isEmpty else { return }
        let current = logs[item].sets.map(\.weight).max() ?? weight(item)
        let value = max(0, ((current + delta) * 100).rounded() / 100)
        for index in logs[item].sets.indices { logs[item].sets[index].weight = value }
        let alternative = items[item].alternative && items[item].exercise.hasAlternative
        items[item].exercise.setWeight(value, at: gym, alternative: alternative)
        onWeightChange?(items[item].exercise.id, value, alternative)
        if case .done = step { rebuildLog() }
    }

    func chooseNext(_ index: Int) {
        guard case .chooseNext(let previous) = step, remainingChoices.contains(index) else { return }
        let item = items.remove(at: index)
        let entry = logs.remove(at: index)
        items.insert(item, at: previous + 1)
        logs.insert(entry, at: previous + 1)
        enterLift(item: previous + 1, set: 1)
    }

    private var restLeadsToSet: Bool {
        if case .rest(let item, let set) = step { return set < items[item].exercise.sets }
        return false
    }

    private func advanceAfterRest(item: Int, next: (item: Int, set: Int)) {
        if next.item == item {
            enterGetReady(item: next.item, set: next.set, renderTrack: true)
        } else {
            guide.pause()
            running = false
            stepStart = nil
            UIApplication.shared.isIdleTimerDisabled = false
            step = .chooseNext(after: item)
            LockScreen.shared.stop(lockID)
        }
    }

    func pause() {
        guard running, let stepStart else { return }
        carried += Date().timeIntervalSince(stepStart)
        self.stepStart = nil
        running = false
        syncLock()
        guide.pause()
        UIApplication.shared.isIdleTimerDisabled = false
    }
    func resume() {
        guard started, step != .done, !isChoosing, !running else { return }
        stepStart = Date()
        running = true
        syncLock()
        if isTimed { guide.play(at: trackOffset + carried) }
        UIApplication.shared.isIdleTimerDisabled = awake
    }
    func toggle() { running ? pause() : resume() }

    /// Extends the current rest, e.g. +30 s when you need a little longer.
    func extendRest(by seconds: Int) {
        guard case .rest = step else { return }
        stepDuration += seconds
        // The pre-rendered track no longer lines up, so render a fresh one from here.
        let left = Int((Double(stepDuration) - elapsedInStep).rounded(.up))
        let current = step
        Task { @MainActor in
            await self.renderTrack(restSeconds: max(1, left), includeGetReady: self.restLeadsToSet)
            guard self.step == current else { return }
            self.trackOffset = -self.elapsedInStep
            if self.running { self.guide.play(at: 0) }
        }
        tick()
    }

    func changeWeight(_ item: Int, by delta: Double) {
        let alternative = items[item].alternative && items[item].exercise.hasAlternative
        let value = max(0, weight(item) + delta)
        items[item].exercise.setWeight(value, at: gym, alternative: alternative)
        onWeightChange?(items[item].exercise.id, value, alternative)
    }

    func toggleAlternative(_ item: Int) {
        guard canSwap(item) else { return }
        items[item].alternative.toggle()
        logs[item].name = name(item)
        logs[item].kind = items[item].exercise.displayKind(alternative: items[item].alternative)
    }

    func setReps(_ reps: Int, item: Int, set: Int) {
        guard logs.indices.contains(item), logs[item].sets.indices.contains(set - 1) else { return }
        logs[item].sets[set - 1].reps = max(0, min(100, reps))
        if case .done = step { rebuildLog() }
    }
    func reps(item: Int, set: Int) -> Int? {
        guard logs.indices.contains(item), logs[item].sets.indices.contains(set - 1) else { return nil }
        return logs[item].sets[set - 1].reps
    }

    /// Log entries you renamed on the summary: no weight suggestion for those.
    private var renamed: Set<UUID> = []
    var suggestions: [WeightSuggestion] {
        Progression.suggestions(for: items, logs: logs).filter { !renamed.contains($0.exerciseID) }
    }

    /// Exercises already in this session (lower-cased), to keep pickers from offering them twice.
    var namesInSession: Set<String> { Set(items.indices.map { name($0).lowercased() }) }

    /// Replace an exercise you have not started yet with another one (long-press on "Choose next").
    func replaceExercise(at index: Int, with exercise: Exercise) {
        guard items.indices.contains(index), logs[index].sets.isEmpty else { return }
        items[index].exercise = exercise
        items[index].alternative = false
        logs[index] = ExerciseLog(exerciseID: exercise.id, name: exercise.name, kind: exercise.kind,
                                  isRehab: items[index].isRehab, sets: [])
    }

    /// You did a different exercise than logged: fix its name on the summary.
    func renameLog(_ index: Int, to exercise: Exercise) {
        guard logs.indices.contains(index) else { return }
        logs[index].name = exercise.name
        logs[index].kind = exercise.kind
        renamed.insert(logs[index].exerciseID)
        if case .done = step { rebuildLog() }
    }

    func end() {
        lockEnabled = false
        LockScreen.shared.stop(lockID)
        timer?.invalidate()
        timer = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        guide.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    /// Ends early but keeps the sets done so far.
    func finishEarly() {
        guard doneSets > 0 else { return }
        finish()
    }

    // MARK: Steps

    private var elapsedInStep: Double {
        carried + (stepStart.map { Date().timeIntervalSince($0) } ?? 0)
    }

    private func beginStep(_ newStep: Step, duration: Int) {
        step = newStep
        stepDuration = duration
        carried = 0
        stepStart = Date()
        running = true
        lastCue = ""
        remaining = duration
        liftSeconds = 0
        syncLock()
        UIApplication.shared.isIdleTimerDisabled = awake
    }

    private func enterGetReady(item: Int, set: Int, renderTrack: Bool) {
        guard getReady > 0 else { enterLift(item: item, set: set, playTone: renderTrack); return }
        beginStep(.getReady(item: item, set: set), duration: getReady)
        guide.pause()
        if renderTrack {
            trackOffset = 0
            let current = step
            Task { @MainActor in
                await self.renderTrack(restSeconds: 0, includeGetReady: true)
                guard self.step == current, self.running else { return }
                self.guide.play(at: self.elapsedInStep)
            }
        }
        buzz(.medium)
    }

    private func enterLift(item: Int, set: Int, playTone: Bool = false) {
        beginStep(.lift(item: item, set: set), duration: 0)
        if playTone { guide.tone() }
        let sets = max(1, items[item].exercise.sets)
        guide.say("Set \(set) of \(sets). \(name(item)). \(items[item].exercise.reps) reps.")
        if haptics && UIApplication.shared.applicationState == .active {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func enterRest(item: Int, set: Int, seconds: Int) {
        beginStep(.rest(item: item, set: set), duration: max(1, seconds))
        trackOffset = 0
        guide.say("Rest. \(spokenDuration(seconds)).")
        let current = step
        Task { @MainActor in
            await self.renderTrack(restSeconds: max(1, seconds), includeGetReady: self.restLeadsToSet)
            guard self.step == current, self.running else { return }
            self.guide.play(at: self.elapsedInStep)
        }
        buzz(.light)
    }

    private func renderTrack(restSeconds: Int, includeGetReady: Bool) async {
        var phases: [WorkoutPhase] = []
        if restSeconds > 0 { phases.append(WorkoutPhase(kind: .rest, duration: restSeconds, round: 0, set: 0, name: "Rest")) }
        if includeGetReady && getReady > 0 {
            phases.append(WorkoutPhase(kind: .prepare, duration: getReady, round: 0, set: 0, name: "Get ready"))
        }
        guard !phases.isEmpty else { return }
        try? await guide.prepare(phases: phases, finalTone: true)
    }

    private func finish() {
        step = .done
        LockScreen.shared.stop(lockID)
        running = false
        stepStart = nil
        timer?.invalidate()
        timer = nil
        guide.stop(deactivate: false)
        guide.say("Session complete. Well done!")
        if haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        UIApplication.shared.isIdleTimerDisabled = false
        rebuildLog()
    }

    private func rebuildLog() {
        let done = logs.filter { !$0.sets.isEmpty }
        if log == nil {
            log = SessionLog(date: startDate, kind: .gym, title: title, gym: gym, duration: elapsedTotal, exercises: done)
        } else {
            log?.exercises = done
        }
    }

    private func spokenDuration(_ seconds: Int) -> String {
        if seconds >= 60 && seconds % 60 == 0 { return seconds == 60 ? "1 minute" : "\(seconds / 60) minutes" }
        return "\(seconds) seconds"
    }

    private func buzz(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        if haptics && UIApplication.shared.applicationState == .active {
            UIImpactFeedbackGenerator(style: style).impactOccurred()
        }
    }

    func refresh() { tick() }

    private func syncLock() {
        guard lockEnabled, started else { return }
        let current = step
        let label, detail: String
        switch current {
        case .rest(let item, let set):
            label = "Rest"
            detail = "Next · \(name(item)) · Set \(set+1)"
        case .getReady(let item, let set):
            label = "Get ready"
            detail = "\(name(item)) · Set \(set)"
        case .lift(let item, let set):
            label = name(item)
            detail = "Set \(set) of \(items[item].exercise.sets) · \(items[item].exercise.reps) reps"
        case .chooseNext, .done:
            LockScreen.shared.stop(lockID)
            return
        }
        let state = LockPhase(id: String(describing: current), title: label, detail: detail,
                              duration: stepDuration, elapsed: elapsedInStep, running: running)
        LockScreen.shared.update(lockID, state, advance: { [weak self] in
            self?.advanceLocked(current)
        }, pause: { [weak self] in self?.pause() }, resume: { [weak self] in self?.resume() })
    }

    func advanceLocked(_ expected: Step) {
        guard started, running, step == expected else { return }
        refresh()
        guard running, step == expected else { return }
        skip()
    }

    private func tick() {
        guard running else { return }
        defer { syncLock() }
        switch step {
        case .lift:
            liftSeconds = Int(elapsedInStep)
        case .getReady(let item, let set):
            let left = Double(stepDuration) - elapsedInStep
            remaining = max(0, Int(left.rounded(.up)))
            countdownCue()
            if left <= 0 { enterLift(item: item, set: set) }
        case .rest(let item, let set):
            let left = Double(stepDuration) - elapsedInStep
            remaining = max(0, Int(left.rounded(.up)))
            countdownCue()
            if left <= 0 {
                guard let next = nextSet(after: item, set: set) else { finish(); return }
                advanceAfterRest(item: item, next: next)
            }
        case .chooseNext, .done:
            break
        }
    }

    private func countdownCue() {
        // Only Get ready counts down; rest ends quietly.
        var lead = 0
        if case .getReady = step { lead = min(10, stepDuration) }
        guard running, remaining > 0, remaining <= lead, remaining < stepDuration else { return }
        let key = "\(remaining)"
        guard key != lastCue else { return }
        lastCue = key
        if cue == .voice, case .rest = step { guide.say("\(remaining)") }
        buzz(.light)
    }
}

