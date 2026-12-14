import SwiftUI
import Combine
import AVFoundation

@MainActor
final class WorkoutSession: ObservableObject {
    let workout: Workout
    let phases: [WorkoutPhase]
    let cue: CueMode
    let countdownSeconds: Int
    @Published private(set) var snapshot: TimelineSnapshot
    @Published private(set) var running = false
    @Published private(set) var preparing = true
    @Published private(set) var finished = false
    @Published var error: String?
    @Published private(set) var actualSeconds: Double = 0

    @Published private(set) var waitingForExercise = false
    @Published private(set) var completedExercises: [ExerciseLog] = []
    private var exerciseStarted: ContinuousClock.Instant?
    private let lockID = UUID()
    private var lockEnabled = false

    func lockVisibility(background: Bool) {
        guard lockEnabled else { return }
        refresh()
        LockScreen.shared.visibility(lockID, background: background)
    }

    private var timer: Timer?
    private var beganAt: ContinuousClock.Instant?
    private var carried = 0.0
    private var accountedAt = 0.0
    private var lastCue = ""
    private var guide = AudioGuide()
    private var observer: NSObjectProtocol?
    private let haptics: Bool
    private let awake: Bool

    init(workout: Workout, cue: CueMode, countdownSeconds: Int, haptics: Bool, awake: Bool) {
        self.workout = workout
        self.phases = workout.phases
        self.cue = cue
        self.countdownSeconds = countdownSeconds
        self.haptics = haptics
        self.awake = awake
        snapshot = .at(0, phases: workout.phases)
    }
    var phase: WorkoutPhase? {
        phases.indices.contains(snapshot.index) ? phases[snapshot.index] : nil
    }
    var nextPhase: WorkoutPhase? {
        phases.indices.contains(snapshot.index + 1) ? phases[snapshot.index + 1] : nil
    }
    private var elapsed: Double {
        guard let beganAt else { return carried }
        let duration = beganAt.duration(to: .now).components
        return carried + Double(duration.seconds) + Double(duration.attoseconds) / 1e18
    }

    func start() async {
        guard preparing else { return }
        lockEnabled = LockMode.current == .notification || (LockMode.current == .player && cue != .off)
        guide.mode = cue
        guide.countdownSeconds = countdownSeconds
        do { try await guide.prepare(phases: phases) }
        catch { self.error = "Audio could not start. You can continue with the on-screen timer." }
        preparing = false
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  raw == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.pause() }
        }
        resume()
    }
    func resume() {
        guard !finished, !preparing, !running, !waitingForExercise else { return }
        beganAt = .now
        accountedAt = carried
        running = true
        UIApplication.shared.isIdleTimerDisabled = awake
        guide.play(at: carried)
        update()
        guard running else { return }
        let newTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.update() }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }
    func pause() {
        guard running else { return }
        update()
        if finished || waitingForExercise { return }
        carried = elapsed
        beganAt = nil
        running = false
        timer?.invalidate()
        timer = nil
        guide.pause()
        syncLock()
        UIApplication.shared.isIdleTimerDisabled = false
    }
    func toggle() { running ? pause() : resume() }

    /// Skips straight to the next interval. No delay: the next phase (usually Get ready) starts now.
    func requestSkip() { skip() }
    func skip() {
        guard !finished, !preparing else { return }
        if running { update() }
        guard !finished else { return }
        let wasWaiting = waitingForExercise
        waitingForExercise = false
        exerciseStarted = nil
        carried = Double(phases.prefix(snapshot.index + 1).reduce(0) { $0 + $1.duration })
        accountedAt = carried
        if running {
            beganAt = .now
            guide.play(at: carried)
        }
        lastCue = ""
        if wasWaiting { resume() } else { update() }
    }

    func finishExercise() {
        guard waitingForExercise, let phase, let id = phase.exerciseID else { return }
        if let exerciseStarted {
            actualSeconds += Double(exerciseStarted.duration(to: .now).components.seconds)
        }
        let set = SetLog(reps: 8, weight: 0)
        if let index = completedExercises.firstIndex(where: { $0.exerciseID == id }) {
            completedExercises[index].sets.append(set)
        } else {
            completedExercises.append(ExerciseLog(exerciseID: id, name: phase.name, kind: .bodyweight, sets: [set]))
        }
        skip()
    }

    private func waitForExercise(at index: Int, elapsed: Double) {
        let start = Double(phases.prefix(index).reduce(0) { $0 + $1.duration })
        if running { actualSeconds += max(0, min(elapsed, start) - accountedAt) }
        carried = start
        accountedAt = start
        beganAt = nil
        snapshot = .at(start, phases: phases)
        waitingForExercise = true
        exerciseStarted = .now
        running = false
        timer?.invalidate()
        timer = nil
        guide.pause()
    }

    /// Jumps past the whole stretch block in one tap.
    func skipStretch() {
        guard !finished, !preparing, phase?.isStretch == true else { return }
        if running { update() }
        guard !finished else { return }
        var end = snapshot.index
        while phases.indices.contains(end) && phases[end].isStretch { end += 1 }
        carried = Double(phases.prefix(end).reduce(0) { $0 + $1.duration })
        accountedAt = carried
        if running { beganAt = .now; guide.play(at: carried) }
        lastCue = ""
        update()
    }
    var inStretch: Bool { phase?.isStretch == true }
    func restartInterval() {
        guard !preparing, !finished, !waitingForExercise else { return }
        if running { update() }
        guard !finished else { return }
        carried = Double(phases.prefix(snapshot.index).reduce(0) { $0 + $1.duration })
        accountedAt = carried
        if running { beganAt = .now; guide.play(at: carried) }
        lastCue = ""
        update()
    }
    func refresh() { if running { update() } }
    private func syncLock() {
        guard lockEnabled, !preparing else { return }
        guard !finished, let phase else { LockScreen.shared.stop(lockID); return }
        let index = snapshot.index
        let detail = nextPhase.map { "Next · \($0.name)" } ?? "Final block"
        let state = LockPhase(id: String(index), title: phase.name, detail: detail,
                              duration: waitingForExercise ? 0 : phase.duration,
                              elapsed: snapshot.phaseProgress * Double(phase.duration),
                              running: running || waitingForExercise)
        LockScreen.shared.update(lockID, state, advance: { [weak self] in
            self?.advanceLocked(index)
        }, pause: { [weak self] in self?.pause() }, resume: { [weak self] in self?.resume() })
    }

    func advanceLocked(_ expected: Int) {
        refresh()
        guard !finished, snapshot.index == expected else { return }
        if waitingForExercise { finishExercise() } else if running { requestSkip() }
    }

    private func update() {
        defer { syncLock() }
        guard !waitingForExercise, !finished else { return }
        let time = elapsed
        let upcoming = TimelineSnapshot.at(time, phases: phases)
        let first = min(snapshot.index, upcoming.index)
        if let index = (first...upcoming.index).first(where: {
            phases.indices.contains($0) && phases[$0].exerciseID != nil &&
            Double(phases.prefix($0).reduce(0) { $0 + $1.duration }) >= accountedAt
        }) {
            waitForExercise(at: index, elapsed: time)
            return
        }
        if running {
            actualSeconds += max(0, min(time, Double(workout.totalDuration)) - accountedAt)
            accountedAt = min(time, Double(workout.totalDuration))
        }
        let previous = snapshot
        snapshot = upcoming
        if snapshot.finished {
            finished = true
            running = false
            carried = Double(workout.totalDuration)
            beganAt = nil
            timer?.invalidate()
            timer = nil
            UIApplication.shared.isIdleTimerDisabled = false
            guide.say("Workout complete. Well done!")
            if haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        } else if running, let phase {
            if previous.index != snapshot.index || lastCue.isEmpty {
                switch phase.kind {
                case .work:
                    guide.say(workout.rounds > 1 ? "\(phase.name). Round \(phase.round) of \(workout.rounds)." : phase.name)
                case .prepare:
                    guide.silenceSpeech()
                default:
                    guide.say(phase.name)
                }
                if haptics && UIApplication.shared.applicationState == .active {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                lastCue = "\(snapshot.index)-\(snapshot.remaining)"
            } else if snapshot.remaining <= CountdownSchedule.lead(for: phases, index: snapshot.index, warning: countdownSeconds)
                        && snapshot.remaining > 0 && snapshot.remaining < phase.duration {
                let key = "\(snapshot.index)-\(snapshot.remaining)"
                if key != lastCue {
                    if cue == .voice && phase.kind != .prepare { guide.say("\(snapshot.remaining)") }
                    if haptics && UIApplication.shared.applicationState == .active {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    lastCue = key
                }
            }
        }
    }
    func end() {
        lockEnabled = false
        LockScreen.shared.stop(lockID)
        if running { pause() }
        timer?.invalidate()
        timer = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        guide.stop()
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

