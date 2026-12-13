import SwiftUI

struct ExerciseSearch: View {
    var preferred: MuscleGroup? = nil
    var excluding: Set<String> = []
    var custom: (() -> Void)? = nil
    let pick: (Exercise) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let results = ExerciseLibrary.search(query, excluding: excluding)
        let groups = [preferred].compactMap { $0 } + MuscleGroup.allCases.filter { $0 != preferred }
        NavigationStack {
            List {
                if results.isEmpty {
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
                                        Image(systemName: "arrow.up.right").font(.caption.bold())
                                            .foregroundStyle(Theme.accent)
                                    }.frame(minHeight: 40).tapArea()
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                if let custom {
                    Button { custom(); dismiss() } label: {
                        Label("Custom exercise", systemImage: "plus").frame(minHeight: 40)
                    }
                }
            }
            .navigationTitle("Exercises").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Exercise or muscle group")
            .autocorrectionDisabled()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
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
