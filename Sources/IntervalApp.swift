import SwiftUI

@main
struct IntervalApp: App {
    @StateObject private var store = WorkoutStore()
    @ViewBuilder private var root: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--session-ui-test") {
            SessionScreen(workout: Workout(name: "Sporten", loop: [TimerBlock(.work, 60), TimerBlock(.rest, 30)], rounds: 3),
                          cue: .off, countdownSeconds: 3, haptics: false, awake: false)
        } else { ContentView() }
        #else
        ContentView()
        #endif
    }
    private var appearance: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-light") { return .light }
        if ProcessInfo.processInfo.arguments.contains("--preview-dark") { return .dark }
        #endif
        return store.appearance.colorScheme
    }
    var body: some Scene {
        WindowGroup {
            root
                .environmentObject(store)
                .preferredColorScheme(appearance)
                .tint(Theme.accent)
                .onAppear { if LockMode.current == .notification { LockScreen.shared.configure() } }
        }
    }
}
