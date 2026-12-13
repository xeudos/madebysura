import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: WorkoutStore
    var body: some View {
        NavigationStack {
            Form {
                Section("Training") {
                    Stepper(value: $store.weeklyGoal, in: 1...7) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Weekly goal · \(store.weeklyGoal)")
                            HStack(spacing: 4) {
                                ForEach(0..<7, id: \.self) { slot in
                                    Capsule().fill(slot < store.weeklyGoal ? Theme.lime : Theme.border)
                                        .frame(width: 14, height: 5)
                                }
                            }.accessibilityHidden(true)
                        }.padding(.vertical, 6)
                    }
                    Picker("Gym", selection: $store.gym) {
                        ForEach(GymLocation.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle(isOn: $store.stretchFirst) { Label("Stretch before gym and runs", systemImage: "figure.flexibility") }
                }
                Section("During workouts") {
                    Picker("Sound", selection: $store.cue) {
                        ForEach(CueMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Countdown warning", selection: $store.countdownSeconds) {
                        Text("Off").tag(0)
                        ForEach(1...10, id: \.self) { Text("\($0) seconds").tag($0) }
                    }
                    Toggle(isOn: $store.haptics) { Label("Haptics", systemImage: "waveform") }
                    Toggle(isOn: $store.keepAwake) { Label("Keep screen awake", systemImage: "sun.max") }
                    DisclosureGroup("How cues work") {
                        Text("Each set starts with 5 seconds to get ready. The countdown warning applies to warm-up and cool-down. Work and rest end quietly.")
                        Text(store.cue == .off ? "Keep the app open to see your cues." : "Audio mixes with your music and plays while locked. Calls pause the timer.")
                    }.font(.subheadline)
                }
                Section {
                    Picker("Appearance", selection: $store.appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Button("Restore starter routines") { store.restoreStarterRoutines() }
                } footer: {
                    Text("Made by Sura · 3.8.1\nYour routines, timers and log stay on this device.")
                }
            }
            .scrollContentBackground(.hidden).background(Theme.background)
            .tint(Theme.accent)
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        }
    }
}

