import SwiftUI

struct ExerciseSearch: View {
    var preferred: MuscleGroup? = nil
    var excluding: Set<String> = []
    var inRoutine: [Exercise] = []
    var removeFromRoutine: ((Exercise) -> Void)? = nil
    var custom: (() -> Void)? = nil
    let pick: (Exercise) -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var machines = false
    @State private var query = ""
    @State private var techniqueExercise: Exercise?

    var body: some View {
        let namesInRoutine = Set(inRoutine.map { $0.name.lowercased() })
        let results = ExerciseLibrary.search(query, excluding: excluding.union(namesInRoutine).union(store.hiddenExercises))
            .filter { exercise in
                if machines { return !Technogym.keywords(exercise.name).isEmpty }
                return !query.isEmpty || Technogym.station(exercise.name) == nil
            }
        let matchingRoutine = inRoutine.filter { ExerciseLibrary.matches($0.name, query: query, group: $0.group) }
        let groups = [preferred].compactMap { $0 } + MuscleGroup.allCases.filter { $0 != preferred }
        NavigationStack {
            List {
                Toggle("Technogym", isOn: $machines)
                if let removeFromRoutine, !matchingRoutine.isEmpty {
                    Section("In this routine") {
                        ForEach(matchingRoutine) { exercise in
                            Text(exercise.name)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                    Button(role: .destructive) { removeFromRoutine(exercise) } label: {
                                        Label("Remove", systemImage: "trash")
                                    }.accessibilityIdentifier("exercise.remove.\(exercise.name)")
                                }
                                .contextMenu { techniqueButton(for: exercise) }
                                .accessibilityAction(named: "Remove from routine") { removeFromRoutine(exercise) }
                        }
                    }
                }
                if results.isEmpty && matchingRoutine.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
                ForEach(groups) { group in
                    let choices = results.filter { $0.group == group }
                    if !choices.isEmpty {
                        Section(group.title) {
                            ForEach(choices) { exercise in
                                Button {
                                    dismiss()
                                    pick(exercise)
                                } label: {
                                    HStack {
                                        Text(exercise.name).foregroundStyle(.primary)
                                        Spacer()
                                    }.frame(minHeight: 44).tapArea()
                                }.buttonStyle(.plain)
                                    .contextMenu { techniqueButton(for: exercise) }
                                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                                        if custom != nil {
                                            Button {
                                                store.hiddenExercises.insert(exercise.name.lowercased())
                                            } label: { Label("Hide", systemImage: "eye.slash") }
                                                .tint(Theme.red)
                                        }
                                    }
                            }
                        }
                    }
                }
                if custom != nil, !store.hiddenExercises.isEmpty {
                    Button("Restore hidden exercises") { store.hiddenExercises.removeAll() }
                }
            }
            .navigationTitle("Exercises").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Exercise, machine or muscle group")
            .autocorrectionDisabled()
            .sheet(item: $techniqueExercise) { exercise in
                ExerciseTechniqueView(exercise: exercise).presentationDetents([.medium, .large])
            }
            .toolbar {
                if let custom {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { custom(); dismiss() } label: { Label("Add custom exercise", systemImage: "plus") }
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
    private func techniqueButton(for exercise: Exercise) -> some View {
        Button { techniqueExercise = exercise } label: {
            Label("Technique", systemImage: "play.rectangle")
        }
    }

}

private struct ExerciseChange: ViewModifier {
    let group: MuscleGroup?
    let excluding: Set<String>
    let pick: (Exercise) -> Void
    @State private var presented = false

    func body(content: Content) -> some View {
        content.contextMenu {
            Button { presented = true } label: {
                Label("Change exercise", systemImage: "magnifyingglass")
            }
        }
        .sheet(isPresented: $presented) {
            ExerciseSearch(preferred: group, excluding: excluding, pick: pick)
        }
    }
}

extension View {
    func changeExercise(group: MuscleGroup?, excluding: Set<String>, pick: @escaping (Exercise) -> Void) -> some View {
        modifier(ExerciseChange(group: group, excluding: excluding, pick: pick))
    }
}
