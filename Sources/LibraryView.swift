import SwiftUI

/// Saved timers. Tap one to load it into the builder.
struct LibraryView: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    private var matching: [Workout] { store.presets.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) } }

    var body: some View {
        NavigationStack {
            List {
                if store.presets.isEmpty {
                    ContentUnavailableView("No saved timers", systemImage: "square.stack",
                        description: Text("Build a timer and save it with the star."))
                        .listRowBackground(Color.clear)
                }
                ForEach(matching) { workout in
                    Button {
                        store.draft = workout
                        dismiss()
                    } label: { card(workout) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { store.duplicateFavorite(workout) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                        Button(role: .destructive) { store.presets.removeAll { $0.id == workout.id } } label: { Label("Delete", systemImage: "trash") }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
                }
                .onDelete { offsets in
                    let ids = offsets.map { matching[$0].id }
                    store.presets.removeAll { ids.contains($0.id) }
                }
                Section {
                    Button {
                        let names = Set(store.presets.map(\.name))
                        store.presets.append(contentsOf: Workout.presets.filter { !names.contains($0.name) })
                    } label: {
                        Label("Restore starter timers", systemImage: "arrow.counterclockwise")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    }.listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Saved timers").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a timer")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func card(_ workout: Workout) -> some View {
        HStack(spacing: 15) {
            ActivityMark(icon: workout.loop.contains { $0.kind == .stretch } ? "figure.flexibility" : "timer", tint: Theme.mint)
            VStack(alignment: .leading, spacing: 7) {
                Text(workout.name).font(.body.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                Text("\(workout.rounds) rounds · \(workout.before.count + workout.loop.count + workout.after.count) blocks")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Text(clockText(workout.totalDuration))
                .font(.body).monospacedDigit().foregroundStyle(.primary)
        }.padding(.vertical, 8).tapArea()
    }
}
