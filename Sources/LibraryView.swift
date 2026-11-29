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
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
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
            .background(AmbientBackground())
            .navigationTitle("Saved timers").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Find a timer")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func card(_ workout: Workout) -> some View {
        HStack(spacing: 15) {
            Image(systemName: workout.loop.contains { $0.kind == .stretch } ? "figure.flexibility" : "timer")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Theme.accent).frame(width: 50, height: 54)
                .glass(Theme.accent, radius: 16)
            VStack(alignment: .leading, spacing: 7) {
                Text(workout.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(.primary).lineLimit(1)
                Text("\(workout.rounds) rounds · \(workout.before.count + workout.loop.count + workout.after.count) blocks")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(workout.loop.prefix(8)) { block in
                        Capsule().fill(Theme.color(block.kind.phase))
                            .frame(width: max(8, min(40, CGFloat(block.duration) / 2)), height: 6)
                    }
                }
            }
            Spacer(minLength: 8)
            Text(clockText(workout.totalDuration))
                .font(Theme.numerals(20, weight: .bold)).monospacedDigit().foregroundStyle(.primary)
        }.padding(16).panel()
    }
}
