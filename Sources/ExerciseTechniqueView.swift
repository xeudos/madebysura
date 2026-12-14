import SwiftUI

struct ExerciseTechniqueView: View {
    let exercise: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playing = true
    @State private var elapsed = 0.0
    @State private var started = Date()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(exercise.name).font(.title2.bold())
                    if let technique = ExerciseTechnique.forExercise(exercise.name) {
                        VStack(alignment: .leading, spacing: 12) {
                            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !playing || reduceMotion)) { context in
                                let running = playing && !reduceMotion
                                let time = elapsed + (running ? max(0, context.date.timeIntervalSince(started)) : 0)
                                let progress = (1 - cos(time * .pi / 1.8)) / 2
                                let alternate = Int(time / 3.6) % 2 == 1
                                let pose = TechniquePose(technique.motion, progress: progress, alternate: alternate)
                                diagram(pose)
                                HStack(spacing: 14) {
                                    if !reduceMotion {
                                        Button {
                                            if playing { elapsed += Date().timeIntervalSince(started) }
                                            else { started = Date() }
                                            playing.toggle()
                                        } label: {
                                            Label(playing ? "Pause animation" : "Play animation",
                                                  systemImage: playing ? "pause.fill" : "play.fill")
                                                .labelStyle(.iconOnly)
                                                .frame(width: 44, height: 44)
                                        }
                                    }
                                    Slider(value: Binding(get: { progress }, set: { value in
                                        playing = false
                                        elapsed = acos(1 - 2*value) * 1.8 / .pi
                                    }), in: 0...1)
                                    .accessibilityLabel("Exercise position")
                                }.tint(Theme.accent)
                            }
                        }.padding(16).glass(radius: 22)
                        Text(technique.cue).font(.body)
                    } else {
                        ContentUnavailableView("No demonstration yet", systemImage: "figure.strengthtraining.traditional",
                                               description: Text("Technique is available for exercises in the built-in library."))
                    }
                }
                .padding(Theme.gutter)
                .frame(maxWidth: 520).frame(maxWidth: .infinity, alignment: .center)
            }
            .background(Theme.background)
            .navigationTitle("Technique").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func diagram(_ pose: TechniquePose) -> some View {
        Canvas { context, size in
            let scale = min(size.width / 240, size.height / 224)
            context.translateBy(x: size.width / 2 - 120 * scale, y: size.height / 2 - 90 * scale)
            context.scaleBy(x: scale, y: scale)
            func point(_ joint: Joint) -> CGPoint { CGPoint(x: joint.x, y: joint.y) }
            var ground = Path()
            ground.move(to: CGPoint(x: 24, y: 186))
            ground.addLine(to: CGPoint(x: 216, y: 186))
            context.stroke(ground, with: .color(.secondary.opacity(0.3)), lineWidth: 1)
            let center = point(pose.head)
            let head = Path(ellipseIn: CGRect(x: center.x - 11, y: center.y - 12, width: 22, height: 24))
            let press = pose.lines.contains { $0.style == .grip }
            var headDrawn = false
            for segment in pose.lines {
                if press && !headDrawn && segment.style == .active {
                    context.fill(head, with: .color(.primary))
                    headDrawn = true
                }
                var path = Path()
                path.move(to: point(segment.start))
                path.addLine(to: point(segment.end))
                let color: Color
                switch segment.style {
                case .equipment: color = .secondary.opacity(0.55)
                case .far: color = .secondary
                case .body: color = .primary
                case .active: color = Theme.accent
                case .steel: color = Theme.blue
                case .plate: color = .primary
                case .grip: color = Theme.accent
                }
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: segment.width, lineCap: .round))
            }
            if !headDrawn { context.fill(head, with: .color(.primary)) }
        }
        .frame(height: 252)
        .accessibilityHidden(true)
    }
}
