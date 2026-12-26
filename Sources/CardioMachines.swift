import SwiftUI

struct CardioMachines: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var minutes = 15
    @State private var workout: Workout?

    var body: some View {
        NavigationStack {
            List {
                Stepper("Duration · \(minutes) min", value: $minutes, in: 1...60)
                Section("Technogym · tap to start") {
                    ForEach(Technogym.cardio.filter { query.isEmpty || ("Technogym " + $0).localizedStandardContains(query) },
                            id: \.self) { name in
                        Button {
                            workout = Workout(name: name, loop: [TimerBlock(.work, minutes * 60, name: name)], rounds: 1)
                        } label: {
                            HStack {
                                Text(name).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "play.fill").font(.footnote)
                            }.frame(minHeight: 44).tapArea()
                        }
                    }
                }
            }
            .navigationTitle("Cardio").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Machine")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .fullScreenCover(item: $workout) { selected in
                SessionScreen(workout: selected, cue: store.cue, countdownSeconds: store.countdownSeconds,
                              haptics: store.haptics, awake: store.keepAwake, logCardio: true)
            }
        }
    }
}
