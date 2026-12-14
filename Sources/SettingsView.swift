import SwiftUI
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: WorkoutStore
    @AppStorage(LockMode.key) private var lockMode: LockMode = .off
    @State private var denied = false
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
                        Text("Get ready plays for 5 seconds before the next set of the same exercise. The countdown warning applies to warm-up and cool-down. Work and rest end quietly.")
                        Text(lockMode == .player && store.cue != .off ? "Interval takes over media playback. Calls pause the timer." : store.cue == .off ? "Keep the app open to see your cues." : "Audio mixes with your music and plays while locked. Calls pause the timer.")
                    }.font(.subheadline)
                }
                Section {
                    Picker("Lock screen", selection: $lockMode) {
                        ForEach(LockMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .onChange(of: lockMode) { _, value in
                        denied = false
                        guard value == .notification else { return }
                        LockScreen.shared.configure()
                        Task {
                            let allowed = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
                            if lockMode == .notification { denied = allowed != true }
                        }
                    }
                    if denied {
                        Text("Allow notifications in iOS Settings. In LiveContainer, enable Fix Local Notifications for Interval.")
                            .foregroundStyle(Theme.orange)
                    }
                } footer: {
                    switch lockMode {
                    case .off:
                        Text("Choose how to control a workout while locked.")
                    case .notification:
                        Text("Keeps music playing. Hold the notification for Next or Set done. Shows the time left when posted and the end time. Use Beeps for background timing.")
                    case .player:
                        Text("Timed blocks only. Uses the media controls for countdown, pause and next. May pause Spotify. Select Beeps or Voice to enable playback.")
                    }
                }
                Section {
                    Picker("Appearance", selection: $store.appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Button("Restore starter routines") { store.restoreStarterRoutines() }
                } footer: {
                    Text("Made by Sura · 3.10.0\nYour routines, timers and log stay on this device.")
                }
            }
            .scrollContentBackground(.hidden).background(Theme.background)
            .tint(Theme.accent)
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
        }
    }
}

