import SwiftUI

struct ExerciseTechniqueView: View {
    let exercise: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle = 0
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
                                let pose = TechniquePose(technique.motion, progress: progress, alternate: alternate, angle: angle)
                                if pose.lines.isEmpty {
                                    Text("Animation unavailable").foregroundStyle(.secondary)
                                } else {
                                    diagram(pose)
                                }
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
                                        elapsed = (alternate && technique.motion == .deadBug ? 3.6 : 0) + acos(1 - 2*value) * 1.8 / .pi
                                    }), in: 0...1)
                                    .accessibilityLabel("Exercise position")
                                    Button {
                                        angle = (angle+1) % 4
                                    } label: {
                                        Image(systemName: "rotate.3d")
                                            .frame(width: 44, height: 44).contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("Rotate view")
                                    .accessibilityValue("View \(angle+1) of 4")
                                    .sensoryFeedback(.selection, trigger: angle)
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
            let box = pose.bounds
            let scale = min(size.width / box.width, size.height / box.height)
            context.translateBy(x: size.width/2-box.midX*scale, y: size.height/2-box.midY*scale)
            context.scaleBy(x: scale, y: scale)
            let colors: [Color] = [
                Theme.cream.opacity(0.90), Theme.accent, .secondary, Theme.blue,
                Theme.blue, .secondary, Theme.cream, .secondary
            ]
            for bone in pose.lines {
                let start = CGPoint(x: bone.a.x, y: bone.a.y)
                let end = CGPoint(x: bone.b.x, y: bone.b.y)
                let color = colors[bone.material]
                let width = bone.width
                var path = Path()
                path.move(to: start)
                path.addLine(to: end)
                if start == end {
                    let rect = CGRect(x: start.x-width/2, y: start.y-width/2, width: width, height: width)
                    context.fill(Path(ellipseIn: rect),with: .color(color))
                    if bone.material == 6 { continue }
                }
                let style = StrokeStyle(lineWidth: width, lineCap: .round)
                context.stroke(path, with: .color(color), style: style)
                if width >= 8 {
                    var highlight = context
                    highlight.translateBy(x: -width*0.08, y: -width*0.12)
                    highlight.stroke(path, with: .color(.white.opacity(0.09)),
                                     style: StrokeStyle(lineWidth: width*0.65, lineCap: .round))
                }
            }
        }
        .frame(height: 285)
        .accessibilityHidden(true)
    }
}
