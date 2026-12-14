import SwiftUI

struct ExerciseTechniqueView: View {
    let exercise: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var playing = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(exercise.name).font(.title2.bold())
                    if let technique = ExerciseTechnique.forExercise(exercise.name) {
                        VStack(alignment: .leading, spacing: 12) {
                            if playing && !reduceMotion {
                                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                                    let seconds = context.date.timeIntervalSinceReferenceDate
                                    diagram(technique.motion, progress: (1 - cos(seconds * .pi / 1.5)) / 2)
                                }
                            } else {
                                diagram(technique.motion, progress: 1)
                            }
                            HStack {
                                Text("Movement path").font(.footnote).foregroundStyle(.secondary)
                                Spacer()
                                if !reduceMotion {
                                    Button {
                                        playing.toggle()
                                    } label: {
                                        Label(playing ? "Pause animation" : "Play animation",
                                              systemImage: playing ? "pause.fill" : "play.fill")
                                            .labelStyle(.iconOnly)
                                            .frame(minWidth: 44, minHeight: 44)
                                    }
                                }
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

    private func diagram(_ motion: ExerciseTechnique.Motion, progress: Double) -> some View {
        Canvas { context, size in
            let points = tracks(motion)
            for track in points {
                func point(_ amount: Double) -> CGPoint {
                    let t = CGFloat(amount)
                    let start = track[0], control = track[1], end = track[2]
                    return CGPoint(x: size.width * ((1-t)*(1-t)*start.x + 2*(1-t)*t*control.x + t*t*end.x),
                                   y: size.height * ((1-t)*(1-t)*start.y + 2*(1-t)*t*control.y + t*t*end.y))
                }
                var path = Path()
                path.move(to: point(0))
                for index in 1...32 { path.addLine(to: point(Double(index) / 32)) }
                context.stroke(path, with: .color(Theme.accent.opacity(0.35)),
                               style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 6]))
                for position in [0.0, 1.0] {
                    let anchor = point(position)
                    let ring = Path(ellipseIn: CGRect(x: anchor.x - 6, y: anchor.y - 6, width: 12, height: 12))
                    context.stroke(ring, with: .color(Theme.accent), lineWidth: 2)
                }
                let marker = point(progress)
                context.fill(Path(ellipseIn: CGRect(x: marker.x - 10, y: marker.y - 10, width: 20, height: 20)),
                             with: .color(Theme.accent))
            }
        }
        .frame(height: 130)
        .accessibilityHidden(true)
    }

    private func tracks(_ motion: ExerciseTechnique.Motion) -> [[CGPoint]] {
        func curve(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat, _ a: CGFloat, _ b: CGFloat) -> [CGPoint] {
            [CGPoint(x: x, y: y), CGPoint(x: u, y: v), CGPoint(x: a, y: b)]
        }
        switch motion {
        case .up: return [curve(0.5, 0.8, 0.5, 0.5, 0.5, 0.2)]
        case .down: return [curve(0.5, 0.2, 0.5, 0.5, 0.5, 0.8)]
        case .push: return [curve(0.22, 0.5, 0.5, 0.5, 0.78, 0.5)]
        case .pull: return [curve(0.78, 0.5, 0.5, 0.5, 0.22, 0.5)]
        case .open: return [curve(0.4, 0.74, 0.2, 0.66, 0.18, 0.3), curve(0.6, 0.74, 0.8, 0.66, 0.82, 0.3)]
        case .close: return tracks(.open).map { Array($0.reversed()) }
        case .arcUp: return [curve(0.35, 0.8, 0.76, 0.64, 0.62, 0.2)]
        case .arcDown: return tracks(.arcUp).map { Array($0.reversed()) }
        case .arcForward: return [curve(0.35, 0.25, 0.67, 0.3, 0.72, 0.77)]
        case .turn: return [curve(0.22, 0.64, 0.5, 0.19, 0.78, 0.64)]
        }
    }
}
