import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: WorkoutStore
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Appearance", selection: $store.appearance) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }.pickerStyle(.segmented).padding(.vertical, 7)
                } header: { Text("Appearance") }
                    .listRowBackground(Color.clear.background(.ultraThinMaterial))

                Section {
                    Picker("Audio guidance", selection: $store.cue) {
                        ForEach(CueMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).padding(.vertical, 7)
                } header: { Text("Sound") } footer: {
                    Text(store.cue == .off
                         ? "Silent mode. Keep the app open to see your cues."
                         : "Cues play with the screen locked and mix with your music. Calls pause the timer.")
                }.listRowBackground(Color.clear.background(.ultraThinMaterial))

                Section {
                    Picker("Countdown warning", selection: $store.countdownSeconds) {
                        Text("Off").tag(0)
                        ForEach(1...10, id: \.self) { Text("\($0) seconds").tag($0) }
                    }
                } footer: {
                    Text("Beeps at the end of warm up and cool down. Work and rest end quietly; Get ready always beeps. Each favorite remembers its own setting.")
                }.listRowBackground(Color.clear.background(.ultraThinMaterial))

                Section {
                    LabeledContent("Get ready before each set", value: "5 s")
                    Stepper(value: $store.weeklyGoal, in: 1...7) {
                        HStack {
                            Text("Weekly goal")
                            Spacer()
                            Text("\(store.weeklyGoal) sessions").foregroundStyle(.secondary)
                        }
                    }
                    Toggle("Start gym and runs with a 10 min stretch", isOn: $store.stretchFirst)
                    Picker("Gym", selection: $store.gym) {
                        ForEach(GymLocation.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Button("Restore starter routines") { store.restoreStarterRoutines() }
                } header: { Text("Gym") } footer: {
                    Text("Lijnbaan uses its own weights where the machines differ. Skip always moves on straight away.")
                }.listRowBackground(Color.clear.background(.ultraThinMaterial))
                Section {
                    Toggle("Haptic countdown", isOn: $store.haptics)
                    Toggle("Keep screen awake", isOn: $store.keepAwake)
                } header: { Text("During your workout") } footer: {
                    Text("Haptics work while the app is open. You can still lock the screen manually.")
                }.listRowBackground(Color.clear.background(.ultraThinMaterial))

                Section {
                    HStack(spacing: 13) {
                        Image(systemName: "timer").font(.system(size: 24, weight: .light))
                            .foregroundStyle(Theme.accent).frame(width: 44, height: 44)
                            .background(Theme.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Interval").font(.system(size: 17, weight: .semibold))
                            Text("Made by Sura · 3.4.0").font(.caption).foregroundStyle(.secondary)
                        }
                    }.padding(.vertical, 6)
                } footer: { Text("Your favorites, routines and log stay on this device. No account, ads, or subscriptions.") }
                    .listRowBackground(Color.clear.background(.ultraThinMaterial))
            }
            .tint(Theme.accent)
            .scrollContentBackground(.hidden).background(AmbientBackground())
            .navigationTitle("Settings")
        }
    }
}

