import SwiftUI

struct ExerciseSearch: View {
    var preferred: MuscleGroup? = nil
    var excluding: Set<String> = []
    var inRoutine: [Exercise] = []
    var removeFromRoutine: ((Exercise) -> Void)? = nil
    let pick: (Exercise) -> Void
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var creating = false
    @State private var draft = Exercise(name: "", weight: 0)
    @State private var saveFailed = false
    @State private var query = ""
    @State private var techniqueExercise: Exercise?

    private var taken: Set<String> {
        Set((Array(excluding) + inRoutine.map(\.name)).map { ExerciseLibrary.key($0) })
    }

    private var warning: String? {
        let key = ExerciseLibrary.key(draft.name)
        if key.isEmpty { return nil }
        if taken.contains(key) { return "Already in this workout." }
        if !store.customNameAvailable(key) { return "Already in your library. Choose another name." }
        if !draft.weight.isFinite || draft.weight < 0 { return "Enter a valid weight." }
        return nil
    }

    private func create() {
        guard warning == nil, !ExerciseLibrary.key(draft.name).isEmpty else { return }
        guard let template = store.createCustomExercise(draft) else { saveFailed = true; return }
        dismiss()
        pick(template)
    }

    var body: some View {
        let results = ExerciseLibrary.search(query, excluding: taken.union(store.hiddenExercises),
                                             custom: store.customExercises)
        let matchingRoutine = inRoutine.filter { ExerciseLibrary.matches($0.name, query: query, group: $0.group) }
        let groups = [preferred].compactMap { $0 } + MuscleGroup.allCases.filter { $0 != preferred }
        let sections: [MuscleGroup?] = groups.map { Optional($0) } + [nil]
        NavigationStack {
            List {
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
                ForEach(sections, id: \.self) { group in
                    let choices = results.filter { $0.group == group }
                    if !choices.isEmpty {
                        Section(group?.title ?? "Other") {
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
                                        if removeFromRoutine != nil {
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
                if removeFromRoutine != nil, !store.hiddenExercises.isEmpty {
                    Button("Restore hidden exercises") { store.hiddenExercises.removeAll() }
                }
            }
            .navigationTitle("Exercises").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Exercise or muscle group")
            .autocorrectionDisabled()
            .sheet(item: $techniqueExercise) { exercise in
                ExerciseTechniqueView(exercise: exercise).presentationDetents([.medium, .large])
            }
            .navigationDestination(isPresented: $creating) {
                ExerciseForm(exercise: $draft, warning: warning)
                    .navigationTitle("New exercise")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save", action: create)
                                .disabled(ExerciseLibrary.key(draft.name).isEmpty || warning != nil)
                                .accessibilityIdentifier("exercise.save")
                        }
                    }
                    .alert("Exercise could not be saved", isPresented: $saveFailed) {
                        Button("OK") {}
                    } message: { Text("Check your available storage and try again.") }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        draft = Exercise(name: query.trimmingCharacters(in: .whitespacesAndNewlines),
                                         weight: 0, group: preferred)
                        creating = true
                    } label: { Label("Add custom exercise", systemImage: "plus") }
                    .accessibilityIdentifier("exercise.create")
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
